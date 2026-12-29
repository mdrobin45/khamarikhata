import 'dart:async';

import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

/// Local SQLite database: the app's source of truth. Works fully offline.
///
/// Every synced table has these columns:
///   id TEXT PRIMARY KEY  (UUID made on the phone)
///   createdAt, updatedAt INTEGER (ms since epoch)
///   deletedAt INTEGER NULL (soft delete, so deletes sync to other devices)
///   dirty INTEGER (1 = not yet sent to the cloud; local only)
class AppDatabase {
  AppDatabase._(this.db);

  final Database db;
  final _changes = StreamController<String>.broadcast();

  /// Emits a table name after every local write. Providers listen to this
  /// to refresh screens, and the sync service to schedule an upload.
  Stream<String> get changes => _changes.stream;

  static const dbName = 'khamari_khata.db';
  static const version = 3;

  /// Tables that are uploaded to Firestore, in dependency order.
  static const syncedTables = [
    'farms',
    'batches',
    'daily_logs',
    'expenses',
    'incomes',
    'vaccinations',
    'medications',
    'hatch_batches',
    'stock_moves',
  ];

  static Future<AppDatabase> open() async {
    final dir = await getDatabasesPath();
    final db = await openDatabase(
      p.join(dir, dbName),
      version: version,
      onConfigure: (db) async => db.execute('PRAGMA foreign_keys = OFF'),
      onCreate: (db, v) async {
        await _createV1(db);
        await _createV2(db);
        await _createV3(db);
      },
      // One block per version. A phone on version 1 runs every block above 1.
      onUpgrade: (db, oldV, newV) async {
        if (oldV < 2) await _createV2(db);
        if (oldV < 3) await _createV3(db);
      },
    );
    return AppDatabase._(db);
  }

  static const _meta = '''
    id TEXT PRIMARY KEY,
    createdAt INTEGER NOT NULL,
    updatedAt INTEGER NOT NULL,
    deletedAt INTEGER,
    dirty INTEGER NOT NULL DEFAULT 1
  ''';

  static Future<void> _createV1(Database db) async {
    final b = db.batch();
    b.execute('''
      CREATE TABLE farms (
        $_meta,
        name TEXT NOT NULL,
        ownerName TEXT,
        address TEXT,
        phone TEXT,
        birdTypes TEXT NOT NULL DEFAULT '',
        business TEXT NOT NULL DEFAULT 'own'
      )''');
    b.execute('''
      CREATE TABLE batches (
        $_meta,
        farmId TEXT,
        name TEXT NOT NULL,
        birdType TEXT NOT NULL,
        breed TEXT,
        businessMode TEXT NOT NULL DEFAULT 'own',
        companyName TEXT,
        startDate TEXT NOT NULL,
        startAgeDays INTEGER NOT NULL DEFAULT 1,
        initialCount INTEGER NOT NULL DEFAULT 0,
        bonusCount INTEGER NOT NULL DEFAULT 0,
        chickPrice REAL,
        supplier TEXT,
        shed TEXT,
        status TEXT NOT NULL DEFAULT 'active',
        closedAt TEXT,
        firstEggDate TEXT,
        notes TEXT,
        sourceHatchBatchId TEXT
      )''');
    b.execute('''
      CREATE TABLE daily_logs (
        $_meta,
        batchId TEXT NOT NULL,
        date TEXT NOT NULL,
        deaths INTEGER NOT NULL DEFAULT 0,
        deathReason TEXT,
        culls INTEGER NOT NULL DEFAULT 0,
        feedKg REAL NOT NULL DEFAULT 0,
        feedType TEXT,
        waterL REAL,
        eggsCollected INTEGER NOT NULL DEFAULT 0,
        eggsBroken INTEGER NOT NULL DEFAULT 0,
        avgWeightG REAL,
        temperature REAL,
        notes TEXT
      )''');
    b.execute('CREATE INDEX idx_logs_batch_date ON daily_logs(batchId, date)');
    b.execute('''
      CREATE TABLE expenses (
        $_meta,
        batchId TEXT,
        date TEXT NOT NULL,
        category TEXT NOT NULL,
        amount REAL NOT NULL DEFAULT 0,
        quantity REAL,
        unit TEXT,
        unitPrice REAL,
        feedKg REAL,
        supplier TEXT,
        paymentMethod TEXT NOT NULL DEFAULT 'cash',
        isCompanySupplied INTEGER NOT NULL DEFAULT 0,
        notes TEXT
      )''');
    b.execute('CREATE INDEX idx_exp_batch ON expenses(batchId, date)');
    b.execute('''
      CREATE TABLE incomes (
        $_meta,
        batchId TEXT,
        date TEXT NOT NULL,
        category TEXT NOT NULL,
        quantity REAL,
        unit TEXT,
        pieces INTEGER,
        birdCount INTEGER,
        weightKg REAL,
        rate REAL,
        amount REAL NOT NULL DEFAULT 0,
        buyer TEXT,
        paymentMethod TEXT NOT NULL DEFAULT 'cash',
        eggKind TEXT,
        notes TEXT
      )''');
    b.execute('CREATE INDEX idx_inc_batch ON incomes(batchId, date)');
    await b.commit(noResult: true);
  }

  /// Version 2: vaccine schedule and medication records.
  static Future<void> _createV2(Database db) async {
    final b = db.batch();
    b.execute('''
      CREATE TABLE vaccinations (
        $_meta,
        batchId TEXT NOT NULL,
        name TEXT NOT NULL,
        disease TEXT,
        dayOfAge INTEGER NOT NULL,
        dueDate TEXT NOT NULL,
        givenDate TEXT,
        status TEXT NOT NULL DEFAULT 'pending',
        method TEXT,
        expenseId TEXT,
        notes TEXT
      )''');
    b.execute('CREATE INDEX idx_vac_batch ON vaccinations(batchId, dueDate)');
    b.execute('''
      CREATE TABLE medications (
        $_meta,
        batchId TEXT NOT NULL,
        name TEXT NOT NULL,
        reason TEXT,
        startDate TEXT NOT NULL,
        days INTEGER NOT NULL DEFAULT 1,
        dose TEXT,
        notes TEXT
      )''');
    b.execute('CREATE INDEX idx_med_batch ON medications(batchId, startDate)');
    await b.commit(noResult: true);
  }

  /// Version 3: hatchery, stock corrections, feed type on purchases.
  /// Hatch costs and chick sales are ordinary expenses and incomes tagged
  /// with hatchBatchId.
  static Future<void> _createV3(Database db) async {
    final b = db.batch();
    b.execute('''
      CREATE TABLE hatch_batches (
        $_meta,
        name TEXT NOT NULL,
        species TEXT NOT NULL,
        incubationDays INTEGER NOT NULL,
        eggSource TEXT NOT NULL DEFAULT 'bought',
        sourceBatchId TEXT,
        supplier TEXT,
        eggCount INTEGER NOT NULL,
        eggPrice REAL,
        setDate TEXT NOT NULL,
        method TEXT,
        candle1Day INTEGER NOT NULL DEFAULT 7,
        candle2Day INTEGER NOT NULL DEFAULT 14,
        candle1Date TEXT,
        infertile INTEGER,
        candle2Date TEXT,
        deadEmbryo INTEGER,
        hatchDate TEXT,
        hatched INTEGER,
        weak INTEGER,
        notes TEXT
      )''');
    b.execute('ALTER TABLE expenses ADD COLUMN hatchBatchId TEXT');
    b.execute('ALTER TABLE incomes ADD COLUMN hatchBatchId TEXT');
    b.execute('ALTER TABLE expenses ADD COLUMN feedType TEXT');
    // Eggs used at home, broken in storage, or counted differently; feed
    // spilled or counted differently. quantity is signed (− removes).
    b.execute('''
      CREATE TABLE stock_moves (
        $_meta,
        kind TEXT NOT NULL,
        date TEXT NOT NULL,
        quantity REAL NOT NULL,
        reason TEXT NOT NULL,
        batchId TEXT,
        feedType TEXT,
        notes TEXT
      )''');
    await b.commit(noResult: true);
  }

  // -------------------------------------------------------------------------
  // Generic helpers used by repositories
  // -------------------------------------------------------------------------

  /// Inserts or replaces a row written by the user: stamps updatedAt and
  /// marks it dirty so the sync service uploads it.
  Future<void> save(String table, Map<String, Object?> row) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final data = Map<String, Object?>.of(row)
      ..putIfAbsent('createdAt', () => now)
      ..['updatedAt'] = now
      ..['dirty'] = 1;
    data['createdAt'] ??= now;
    await db.insert(table, data, conflictAlgorithm: ConflictAlgorithm.replace);
    _changes.add(table);
  }

  /// Soft delete: keeps the row with deletedAt so the delete reaches the cloud.
  Future<void> softDelete(String table, String id) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    await db.update(table, {'deletedAt': now, 'updatedAt': now, 'dirty': 1},
        where: 'id = ?', whereArgs: [id]);
    _changes.add(table);
  }

  /// Writes a row that came from the cloud (not dirty, keeps its timestamps).
  Future<void> applyRemote(String table, Map<String, Object?> row) async {
    // Drop fields this app version does not know (written by a newer version).
    final known = await _columns(table);
    final data = <String, Object?>{
      for (final e in row.entries)
        if (known.contains(e.key)) e.key: e.value,
    }..['dirty'] = 0;
    await db.insert(table, data, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  final _columnCache = <String, Set<String>>{};

  Future<Set<String>> _columns(String table) async {
    final cached = _columnCache[table];
    if (cached != null) return cached;
    final info = await db.rawQuery('PRAGMA table_info($table)');
    final cols = info.map((r) => r['name'] as String).toSet();
    _columnCache[table] = cols;
    return cols;
  }

  /// Notifies listeners after a batch of remote writes.
  void notify(String table) => _changes.add(table);

  /// Marks every row dirty, e.g. after a guest signs in with Google so all
  /// their local data is uploaded.
  Future<void> markAllDirty() async {
    for (final t in syncedTables) {
      await db.update(t, {'dirty': 1});
    }
  }

  /// Removes all local data (used on logout when the user chooses to).
  Future<void> clearAll() async {
    for (final t in syncedTables) {
      await db.delete(t);
    }
    for (final t in syncedTables) {
      _changes.add(t);
    }
  }

  /// Number of rows waiting to be uploaded.
  Future<int> pendingCount() async {
    var total = 0;
    for (final t in syncedTables) {
      final r = await db.rawQuery('SELECT COUNT(*) AS c FROM $t WHERE dirty = 1');
      total += (r.first['c'] as int?) ?? 0;
    }
    return total;
  }
}
