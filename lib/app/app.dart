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
      // Text size: follow the phone's font setting but cap it at 1.1×, and
      // shrink a little on narrow screens (the design is for ~400 dp wide),
      // so Bangla text doesn't wrap or overflow on small phones.
      builder: (context, child) {
        final mq = MediaQuery.of(context);
        final user = (mq.textScaler.scale(100) / 100).clamp(0.9, 1.1).toDouble();
        final fit = (mq.size.width / 400).clamp(0.82, 1.0).toDouble();
        return MediaQuery(
          data: mq.copyWith(textScaler: TextScaler.linear(user * fit)),
          child: child!,
        );
      },
    );
  }
}
