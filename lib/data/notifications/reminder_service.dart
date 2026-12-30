import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../../core/bn.dart';
import '../db/app_database.dart';
import '../models/models.dart';

/// Local reminders for vaccine doses (7 pm the evening before and 7 am on
/// the day) and hatchery steps (7 am on candling days, evening before and
/// morning of hatch day). Works offline; nothing goes through a server.
///
/// Payload: a batch id for vaccines, `hatch:<id>` for hatchery steps.
///
/// Strategy: whenever the schedule changes, cancel everything and schedule
/// the next [maxDoses] pending doses again (iOS keeps at most 64 pending
/// notifications, two per dose stays well under that).
///
/// Written for flutter_local_notifications 19.x. Times are passed as exact
/// instants (TZDateTime.from keeps the moment), so the device's time zone
/// setting does not need to be looked up.
class ReminderService {
  ReminderService(this._db);

  final AppDatabase _db;
  final _plugin = FlutterLocalNotificationsPlugin();
  final _opened = StreamController<String?>.broadcast();
  bool _ready = false;
  Timer? _debounce;
  StreamSubscription<String>? _sub;

  static const maxDoses = 24;
  static const maxHatchSteps = 8;
  static const eveningHour = 19;
  static const morningHour = 7;

  /// Emits a batch id when the user taps a reminder.
  Stream<String?> get opened => _opened.stream;

  /// Batch id of the reminder that launched the app, if any.
  String? launchPayload;

  static const _details = NotificationDetails(
    android: AndroidNotificationDetails(
      'vaccine_reminders',
      'ভ্যাকসিনের রিমাইন্ডার',
      channelDescription: 'ভ্যাকসিন দেওয়ার আগের সন্ধ্যায় ও সেদিন সকালে মনে করিয়ে দেয়',
      importance: Importance.high,
      priority: Priority.high,
    ),
    iOS: DarwinNotificationDetails(),
  );

  Future<void> init() async {
    try {
      tzdata.initializeTimeZones();
      const settings = InitializationSettings(
        android: AndroidInitializationSettings('@drawable/ic_notification'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      );
      await _plugin.initialize(
        settings,
        onDidReceiveNotificationResponse: (r) => _opened.add(r.payload),
      );
      final launch = await _plugin.getNotificationAppLaunchDetails();
      if (launch?.didNotificationLaunchApp ?? false) {
        launchPayload = launch!.notificationResponse?.payload;
      }
      _ready = true;
    } catch (e) {
      debugPrint('Reminders unavailable: $e');
      return;
    }

    _sub = _db.changes.where((t) => t == 'vaccinations' || t == 'batches' || t == 'hatch_batches').listen((_) {
      _debounce?.cancel();
      _debounce = Timer(const Duration(seconds: 2), () => unawaited(reschedule()));
    });
    await reschedule();
  }

  Future<void> dispose() async {
    _debounce?.cancel();
    await _sub?.cancel();
    await _opened.close();
  }

  /// Asks for permission to show notifications (Android 13+, iOS).
  /// Safe to call often: the system only asks when it still can.
  Future<void> requestPermission() async {
    if (!_ready) return;
    try {
      if (Platform.isAndroid) {
        await _plugin
            .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
            ?.requestNotificationsPermission();
      } else if (Platform.isIOS) {
        await _plugin
            .resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>()
            ?.requestPermissions(alert: true, badge: true, sound: true);
      }
    } catch (e) {
      debugPrint('Notification permission request failed: $e');
    }
  }

  Future<void> reschedule() async {
    if (!_ready) return;
    try {
      await _plugin.cancelAll();
      final now = DateTime.now();
      final rows = await _db.db.rawQuery(
        'SELECT v.name, v.method, v.dueDate, v.batchId, b.name AS batchName '
        'FROM vaccinations v JOIN batches b ON b.id = v.batchId '
        "WHERE v.deletedAt IS NULL AND b.deletedAt IS NULL AND b.status = 'active' "
        "AND v.status = 'pending' AND v.dueDate >= ? "
        'ORDER BY v.dueDate ASC LIMIT ?',
        [dbDate(now), maxDoses],
      );

      var id = 1;
      for (final r in rows) {
        final due = parseDbDate(r['dueDate'] as String);
        final name = r['name'] as String;
        final batchName = r['batchName'] as String;
        final method = r['method'] as String?;
        final batchId = r['batchId'] as String;
        final how = method == null ? '' : ' ($method)';

        final evening = DateTime(due.year, due.month, due.day - 1, eveningHour);
        final morning = DateTime(due.year, due.month, due.day, morningHour);

        if (evening.isAfter(now)) {
          await _schedule(id++, evening, 'আগামীকাল ভ্যাকসিন: $name',
              '$batchName$how · প্রস্তুতি নিয়ে রাখুন', batchId);
        }
        if (morning.isAfter(now)) {
          await _schedule(id++, morning, 'আজ ভ্যাকসিন: $name', '$batchName$how · দেওয়ার পর অ্যাপে চিহ্ন দিন',
              batchId);
        }
      }
      await _scheduleHatchery(now, id);
    } catch (e) {
      debugPrint('Scheduling reminders failed: $e');
    }
  }

  Future<void> _scheduleHatchery(DateTime now, int firstId) async {
    var id = firstId;
    final rows = await _db.db.query('hatch_batches', where: 'deletedAt IS NULL AND hatchDate IS NULL');
    final hatches = rows.map(HatchBatch.fromMap).toList();
    var steps = 0;
    for (final h in hatches) {
      if (steps >= maxHatchSteps) break;
      final pending = <(DateTime, String)>[
        if (h.candle1Date == null) (h.candle1Due, 'ক্যান্ডলিং-১'),
        if (h.candle2Date == null) (h.candle2Due, 'ক্যান্ডলিং-২'),
        (h.expectedHatch, 'ফোটার দিন'),
      ];
      for (final (due, label) in pending) {
        final morning = DateTime(due.year, due.month, due.day, morningHour);
        if (morning.isAfter(now)) {
          await _schedule(id++, morning, 'আজ $label: ${h.name}',
              '${h.species.label} · ${bnDigits(h.eggsInIncubator)}টি ডিম · ফলাফল অ্যাপে লিখুন', 'hatch:${h.id}');
          steps++;
        }
        if (label == 'ফোটার দিন') {
          final evening = DateTime(due.year, due.month, due.day - 1, eveningHour);
          if (evening.isAfter(now)) {
            await _schedule(id++, evening, 'আগামীকাল ফোটার দিন: ${h.name}',
                'মেশিনের তাপ ও আর্দ্রতা দেখে নিন', 'hatch:${h.id}');
          }
        }
      }
    }
  }

  Future<void> _schedule(int id, DateTime at, String title, String body, String batchId) {
    return _plugin.zonedSchedule(
      id,
      title,
      body,
      tz.TZDateTime.from(at, tz.local),
      _details,
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      payload: batchId,
    );
  }
}
