import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app/app.dart';
import 'data/auth/auth_service.dart';
import 'data/db/app_database.dart';
import 'data/notifications/reminder_service.dart';
import 'data/sync/sync_service.dart';
import 'state/providers.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);

  // Everything below works offline. Firebase is optional: without its config
  // files the app runs in guest mode only.
  final results = await Future.wait([
    AppDatabase.open(),
    SharedPreferences.getInstance(),
    AuthService.initFirebase(),
  ]);
  final db = results[0] as AppDatabase;
  final prefs = results[1] as SharedPreferences;
  final firebaseReady = results[2] as bool;

  final auth = AuthService(available: firebaseReady);
  final session = Session(prefs);
  final sync = SyncService(db: db, auth: auth, prefs: prefs)..start();
  final reminders = ReminderService(db);
  await reminders.init();

  runApp(ProviderScope(
    overrides: [
      databaseProvider.overrideWithValue(db),
      prefsProvider.overrideWithValue(prefs),
      authServiceProvider.overrideWithValue(auth),
      syncServiceProvider.overrideWithValue(sync),
      reminderServiceProvider.overrideWithValue(reminders),
      sessionProvider.overrideWith((ref) => session),
    ],
    child: const KhamariKhataApp(),
  ));
}
