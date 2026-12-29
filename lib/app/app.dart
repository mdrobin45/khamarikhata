import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../state/providers.dart';
import 'router.dart';
import 'theme.dart';

class KhamariKhataApp extends ConsumerStatefulWidget {
  const KhamariKhataApp({super.key});

  @override
  ConsumerState<KhamariKhataApp> createState() => _KhamariKhataAppState();
}

class _KhamariKhataAppState extends ConsumerState<KhamariKhataApp> {
  late final _router = buildRouter(ref.read(sessionProvider));
  StreamSubscription<String?>? _reminderTaps;

  @override
  void initState() {
    super.initState();
    final reminders = ref.read(reminderServiceProvider);
    // Tapping a vaccine reminder opens that batch's vaccine list.
    _reminderTaps = reminders.opened.listen(_openVaccines);
    final launch = reminders.launchPayload;
    if (launch != null) {
      reminders.launchPayload = null;
      WidgetsBinding.instance.addPostFrameCallback((_) => _openVaccines(launch));
    }
  }

  void _openVaccines(String? payload) {
    if (!ref.read(sessionProvider).onboarded) return;
    if (payload != null && payload.startsWith('hatch:')) {
      _router.push(Routes.hatch(payload.substring(6)));
    } else {
      _router.push(Routes.vaccines(batchId: payload));
    }
  }

  @override
  void dispose() {
    _reminderTaps?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'খামারি খাতা',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      routerConfig: _router,
      locale: const Locale('bn', 'BD'),
      supportedLocales: const [Locale('bn', 'BD'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      // Keep text readable for older users, but stop very large system
      // font sizes from breaking the layout.
      builder: (context, child) {
        final mq = MediaQuery.of(context);
        final scale = mq.textScaler.clamp(minScaleFactor: 0.9, maxScaleFactor: 1.25);
        return MediaQuery(data: mq.copyWith(textScaler: scale), child: child!);
      },
    );
  }
}
