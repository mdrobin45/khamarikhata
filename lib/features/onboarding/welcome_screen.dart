import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../data/auth/auth_service.dart';
import '../../state/providers.dart';
import '../../widgets/ui.dart';
import 'sync_merge_screen.dart';

/// Screen 1: welcome and login (design: Welcome.html).
class WelcomeScreen extends ConsumerStatefulWidget {
  const WelcomeScreen({super.key});

  @override
  ConsumerState<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends ConsumerState<WelcomeScreen> {
  bool _busy = false;

  Future<void> _google() async {
    setState(() => _busy = true);
    try {
      // Signs in, then uploads guest data / downloads earlier cloud data
      // (asking first if both exist).
      final ok = await signInAndConnect(context, ref);
      if (!ok || !mounted) return;
      final session = ref.read(sessionProvider);
      final farm = await ref.read(farmRepoProvider).current();
      if (!mounted) return;
      if (farm != null) {
        // Returning user on a new phone: the farm came from the cloud.
        await session.setOnboarded(true);
        if (mounted) context.go(Routes.home);
      } else {
        context.go(Routes.farmInfo);
      }
    } on AuthUnavailable {
      if (mounted) {
        showToast(context, 'Google লগইন এখনো চালু হয়নি। আপাতত গেস্ট হিসেবে চালান।');
      }
    } catch (e) {
      if (mounted) showToast(context, 'লগইন হয়নি। ইন্টারনেট সংযোগ দেখে আবার চেষ্টা করুন।');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _guest() async {
    final choice = await showDialog<String>(
      context: context,
      barrierColor: const Color(0x8C0E1E12),
      builder: (_) => const GuestWarningDialog(),
    );
    if (!mounted) return;
    if (choice == 'google') {
      await _google();
    } else if (choice == 'guest') {
      await ref.read(sessionProvider).setMode(LoginMode.guest);
      if (mounted) context.go(Routes.farmInfo);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, c) => SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: c.maxHeight),
              child: Column(
                children: [
                  const SizedBox(height: 28),
                  const AppLogo(size: 34),
                  const SizedBox(height: 14),
                  Text('খামারের হিসাব রাখুন সহজে',
                      textAlign: TextAlign.center,
                      style: AppFonts.heading(size: 28, weight: FontWeight.w800)),
                  const SizedBox(height: 6),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: Text('মুরগি, হাঁস, কোয়েল ও হ্যাচারির সব হিসাব এক জায়গায়',
                        textAlign: TextAlign.center,
                        style: AppFonts.body(size: 15, color: AppColors.textSub)),
                  ),
                  const SizedBox(height: 18),
                  const AspectRatio(
                    aspectRatio: 390 / 320,
                    child: Svg('assets/svg/scene.svg'),
                  ),
                  const SizedBox(height: 18),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Column(children: [
                      KButton(
                        label: _busy ? 'অপেক্ষা করুন…' : 'Google দিয়ে লগইন করুন',
                        leading: const _GoogleMark(),
                        onPressed: _busy ? null : _google,
                      ),
                      const SizedBox(height: 12),
                      KButton(
                        label: 'গেস্ট হিসেবে চালিয়ে যান',
                        style: BtnStyle.outline,
                        onPressed: _busy ? null : _guest,
                      ),
                      const SizedBox(height: 12),
                      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                        const Icon(Icons.cloud_done_outlined, size: 18, color: AppColors.textSub),
                        const SizedBox(width: 6),
                        Flexible(child: Text('লগইন করলে ডাটা ক্লাউডে ব্যাকআপ থাকবে',
                            style: AppFonts.body(size: 14, color: AppColors.textSub))),
                      ]),
                    ]),
                  ),
                  const SizedBox(height: 24),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _GoogleMark extends StatelessWidget {
  const _GoogleMark();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 40,
      height: 40,
      decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
      alignment: Alignment.center,
      child: Text('G',
          style: AppFonts.heading(size: 22, weight: FontWeight.w800, color: const Color(0xFF4285F4))),
    );
  }
}

/// Guest warning (design: GuestWarning.html). Pops 'google' or 'guest'.
class GuestWarningDialog extends StatelessWidget {
  const GuestWarningDialog({super.key});

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: AppColors.cream,
      insetPadding: const EdgeInsets.symmetric(horizontal: 18),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Center(child: Circ(icon: Icons.phone_android, tone: Tone.yellow, size: 64)),
            const SizedBox(height: 14),
            Text('গেস্ট হিসেবে চালাবেন?',
                textAlign: TextAlign.center, style: AppFonts.heading(size: 24, weight: FontWeight.w800)),
            const SizedBox(height: 10),
            Text.rich(
              TextSpan(children: [
                const TextSpan(text: 'আপনার সব ডাটা শুধু এই ফোনে থাকবে। '),
                TextSpan(
                  text: 'ফোন হারালে, নষ্ট হলে বা অ্যাপ মুছে ফেললে সব হিসাবও হারিয়ে যাবে।',
                  style: AppFonts.body(size: 16, weight: FontWeight.w700, color: AppColors.redDark),
                ),
              ]),
              textAlign: TextAlign.center,
              style: AppFonts.body(size: 16),
            ),
            const SizedBox(height: 14),
            KCard(
              style: CardStyle.tinted,
              padding: const EdgeInsets.all(12),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Icon(Icons.cloud_upload_outlined, color: AppColors.greenMid),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                      'পরে যেকোনো সময় সেটিংস থেকে Google দিয়ে লগইন করলে আগের সব ডাটা ক্লাউডে উঠে যাবে।',
                      style: AppFonts.body(size: 14, height: 1.4)),
                ),
              ]),
            ),
            const SizedBox(height: 16),
            KButton(
              label: 'Google দিয়ে লগইন করুন',
              leading: const _GoogleMark(),
              onPressed: () => Navigator.of(context).pop('google'),
            ),
            const SizedBox(height: 10),
            KButton(
              label: 'বুঝেছি, গেস্ট হিসেবে চালাই',
              style: BtnStyle.outline,
              onPressed: () => Navigator.of(context).pop('guest'),
            ),
          ],
        ),
      ),
    );
  }
}
