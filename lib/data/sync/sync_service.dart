import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../auth/auth_service.dart';
import '../db/app_database.dart';

enum SyncPhase { guest, idle, syncing, offline, error }

/// Counts shown on the "দুই জায়গায় ডাটা পাওয়া গেছে" screen.
@immutable
class DataSummary {
  const DataSummary({required this.batches, required this.entries, this.lastUpdated});
  final int batches;

  /// Daily entries, expenses and incomes.
  final int entries;
  final DateTime? lastUpdated;

  bool get isEmpty => batches == 0 && entries == 0;
}

@immutable
class SyncState {
  const SyncState({required this.phase, this.pending = 0, this.lastSyncAt, this.error});
  final SyncPhase phase;
  final int pending;
  final DateTime? lastSyncAt;
  final String? error;

  SyncState copyWith({SyncPhase? phase, int? pending, DateTime? lastSyncAt, String? error}) =>
      SyncState(
        phase: phase ?? this.phase,
        pending: pending ?? this.pending,
        lastSyncAt: lastSyncAt ?? this.lastSyncAt,
        error: error,
      );
}

/// Two-way sync between the local SQLite database and Firestore.
///
/// Firestore layout: users/{uid}/{table}/{rowId}, one document per row.
///  1. Push: rows with dirty = 1 are written to Firestore, then marked clean
///     (only if they were not edited again meanwhile).
///  2. Pull: documents with updatedAt newer than the last pulled value are
///     applied locally, unless the local copy is dirty and newer.
/// Conflicts: last write wins by updatedAt (fine for a single user).
class SyncService {
  SyncService({required this.db, required this.auth, required this.prefs});

  final AppDatabase db;
  final AuthService auth;
  final SharedPreferences prefs;

  final _state = StreamController<SyncState>.broadcast();
  SyncState _current = const SyncState(phase: SyncPhase.guest);
  bool _running = false;
  bool _again = false;

  /// Set while signing in, so guest rows are not uploaded before the user
  /// decides between merging and keeping only the cloud data.
  bool _paused = false;

  void pause() => _paused = true;
  void resume() => _paused = false;
  Timer? _debounce;
  StreamSubscription<String>? _dbSub;
  StreamSubscription<List<ConnectivityResult>>? _netSub;

  Stream<SyncState> get states => _state.stream;
  SyncState get current => _current;

  static const _lastSyncKey = 'sync.lastSyncAt';
  static String _cursorKey(String table) => 'sync.cursor.$table';

  void _emit(SyncState s) {
    _current = s;
    _state.add(s);
  }

  /// Starts listening for local changes and network changes.
  void start() {
    final last = prefs.getInt(_lastSyncKey);
    _emit(SyncState(
      phase: auth.user == null ? SyncPhase.guest : SyncPhase.idle,
      lastSyncAt: last == null ? null : DateTime.fromMillisecondsSinceEpoch(last),
    ));

    _dbSub = db.changes.listen((_) {
      _debounce?.cancel();
      _debounce = Timer(const Duration(seconds: 3), () => unawaited(syncNow()));
    });

    _netSub = Connectivity().onConnectivityChanged.listen((results) {
      final online = results.any((r) => r != ConnectivityResult.none);
      if (online) unawaited(syncNow());
    });

    unawaited(syncNow());
  }

  Future<void> dispose() async {
    _debounce?.cancel();
    await _dbSub?.cancel();
    await _netSub?.cancel();
    await _state.close();
  }

  static const _entryTables = ['daily_logs', 'expenses', 'incomes'];

  /// What this phone holds (live rows).
  Future<DataSummary> localSummary() async {
    Future<int> count(String t) async {
      final r = await db.db.rawQuery('SELECT COUNT(*) AS c FROM $t WHERE deletedAt IS NULL');
      return (r.first['c'] as int?) ?? 0;
    }

    var entries = 0;
    for (final t in _entryTables) {
      entries += await count(t);
    }
    return DataSummary(batches: await count('batches'), entries: entries);
  }

  /// What the signed-in user's cloud holds, or null when it can't be read
  /// (offline, not signed in). Counts include deleted rows; close enough
  /// for deciding whether to ask.
  Future<DataSummary?> cloudSummary() async {
    final user = auth.user;
    if (user == null) return null;
    try {
      final root = FirebaseFirestore.instance.collection('users').doc(user.uid);
      Future<int> count(String t) async => (await root.collection(t).count().get()).count ?? 0;
      var entries = 0;
      for (final t in _entryTables) {
        entries += await count(t);
      }
      final latest = await root.collection('farms').orderBy('updatedAt', descending: true).limit(1).get();
      final ms = latest.docs.isEmpty ? null : (latest.docs.first.data()['updatedAt'] as num?)?.toInt();
      return DataSummary(
        batches: await count('batches'),
        entries: entries,
        lastUpdated: ms == null ? null : DateTime.fromMillisecondsSinceEpoch(ms),
      );
    } catch (e) {
      debugPrint('Cloud summary failed: $e');
      return null;
    }
  }

  /// "দুটো মিলিয়ে নিন": upload guest data, download cloud data, keep one farm.
  Future<void> mergeGuestData(Future<void> Function() consolidate) async {
    await onSignedIn();
    await consolidate();
    await syncNow();
  }

  /// "শুধু ক্লাউডেরটা রাখুন": delete guest data on this phone, then download.
  Future<void> replaceWithCloud() async {
    _paused = false;
    await db.clearAll();
    for (final t in AppDatabase.syncedTables) {
      await prefs.remove(_cursorKey(t));
    }
    await syncNow();
  }

  /// Deletes everything this user stored in Firestore. Local data stays.
  Future<void> deleteCloudData() async {
    final user = auth.user;
    if (user == null) return;
    _paused = true;
    try {
      final root = FirebaseFirestore.instance.collection('users').doc(user.uid);
      for (final table in AppDatabase.syncedTables) {
        while (true) {
          final snap = await root.collection(table).limit(400).get();
          if (snap.docs.isEmpty) break;
          final batch = FirebaseFirestore.instance.batch();
          for (final d in snap.docs) {
            batch.delete(d.reference);
          }
          await batch.commit();
        }
      }
    } finally {
      _paused = false;
    }
  }

  /// Call after a guest signs in: uploads everything stored locally.
  Future<void> onSignedIn() async {
    _paused = false;
    await db.markAllDirty();
    for (final t in AppDatabase.syncedTables) {
      await prefs.remove(_cursorKey(t));
    }
    await syncNow();
  }

  Future<void> onSignedOut() async {
    for (final t in AppDatabase.syncedTables) {
      await prefs.remove(_cursorKey(t));
    }
    await prefs.remove(_lastSyncKey);
    _emit(const SyncState(phase: SyncPhase.guest));
  }

  Future<void> syncNow() async {
    if (_paused) return;
    final user = auth.user;
    if (user == null) {
      _emit(SyncState(phase: SyncPhase.guest, pending: await db.pendingCount()));
      return;
    }
    if (_running) {
      _again = true;
      return;
    }
    _running = true;
    try {
      final net = await Connectivity().checkConnectivity();
      if (net.every((r) => r == ConnectivityResult.none)) {
        _emit(_current.copyWith(phase: SyncPhase.offline, pending: await db.pendingCount()));
        return;
      }
      _emit(_current.copyWith(phase: SyncPhase.syncing));
      final root = FirebaseFirestore.instance.collection('users').doc(user.uid);
      await _push(root);
      await _pull(root);
      final now = DateTime.now();
      await prefs.setInt(_lastSyncKey, now.millisecondsSinceEpoch);
      _emit(SyncState(phase: SyncPhase.idle, pending: await db.pendingCount(), lastSyncAt: now));
    } catch (e) {
      debugPrint('Sync failed: $e');
      _emit(_current.copyWith(
          phase: SyncPhase.error, pending: await db.pendingCount(), error: e.toString()));
    } finally {
      _running = false;
      if (_again) {
        _again = false;
        unawaited(syncNow());
      }
    }
  }

  Future<void> _push(DocumentReference<Map<String, dynamic>> root) async {
    for (final table in AppDatabase.syncedTables) {
      final rows = await db.db.query(table, where: 'dirty = 1');
      // Firestore batches hold at most 500 writes.
      for (var i = 0; i < rows.length; i += 400) {
        final chunk = rows.sublist(i, i + 400 > rows.length ? rows.length : i + 400);
        final batch = FirebaseFirestore.instance.batch();
        for (final row in chunk) {
          final data = Map<String, dynamic>.of(row)..remove('dirty');
          batch.set(root.collection(table).doc(row['id'] as String), data);
        }
        await batch.commit();
        for (final row in chunk) {
          await db.db.update(table, {'dirty': 0},
              where: 'id = ? AND updatedAt = ?', whereArgs: [row['id'], row['updatedAt']]);
        }
      }
    }
  }

  Future<void> _pull(DocumentReference<Map<String, dynamic>> root) async {
    for (final table in AppDatabase.syncedTables) {
      final cursor = prefs.getInt(_cursorKey(table)) ?? 0;
      final snap = await root
          .collection(table)
          .where('updatedAt', isGreaterThan: cursor)
          .orderBy('updatedAt')
          .get();
      if (snap.docs.isEmpty) continue;

      var maxSeen = cursor;
      for (final doc in snap.docs) {
        final remote = doc.data();
        final remoteUpdated = (remote['updatedAt'] as num?)?.toInt() ?? 0;
        if (remoteUpdated > maxSeen) maxSeen = remoteUpdated;

        final local = await db.db.query(table,
            columns: ['updatedAt', 'dirty'], where: 'id = ?', whereArgs: [doc.id], limit: 1);
        if (local.isNotEmpty) {
          final localUpdated = (local.first['updatedAt'] as int?) ?? 0;
          final localDirty = (local.first['dirty'] as int?) == 1;
          if (localDirty && localUpdated >= remoteUpdated) continue; // keep local edit
          if (!localDirty && localUpdated == remoteUpdated) continue; // already have it
        }
        await db.applyRemote(table, _toSqlRow(remote, doc.id));
      }
      await prefs.setInt(_cursorKey(table), maxSeen);
      db.notify(table);
    }
  }

  /// Firestore returns numbers as int/double and may include fields from
  /// newer app versions; keep only plain values SQLite understands.
  Map<String, Object?> _toSqlRow(Map<String, dynamic> remote, String id) {
    final row = <String, Object?>{'id': id};
    remote.forEach((k, v) {
      if (k == 'id') return;
      if (v == null || v is num || v is String) {
        row[k] = v;
      } else if (v is bool) {
        row[k] = v ? 1 : 0;
      } else if (v is Timestamp) {
        row[k] = v.millisecondsSinceEpoch;
      }
    });
    return row;
  }
}
