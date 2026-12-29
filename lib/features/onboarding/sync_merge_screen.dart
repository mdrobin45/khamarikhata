import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../core/bn.dart';
import '../../data/sync/sync_service.dart';
import '../../state/providers.dart';
import '../../widgets/ui.dart';

/// Signs in with Google and connects this phone's data to the account.
/// When both the phone (guest data) and the cloud hold data, asks how to
/// combine them (design: SyncMerge.html).
///
/// Returns false when sign-in was cancelled. Throws what
/// AuthService.signInWithGoogle throws.
Future<bool> signInAndConnect(BuildContext context, WidgetRef ref) async {
  final sync = ref.read(syncServiceProvider);
  sync.pause();
  try {
    final user = await ref.read(authServiceProvider).signInWithGoogle();
    if (user == null) return false;
    await ref.read(sessionProvider).setMode(LoginMode.google);

    final local = await sync.localSummary();
    final cloud = local.isEmpty ? null : await sync.cloudSummary();
    if (cloud == null || cloud.isEmpty || !context.mounted) {
      // Nothing to choose between: upload what is here, download the rest.
      await sync.onSignedIn();
      return true;
    }
    await Navigator.of(context, rootNavigator: true).push<void>(MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => SyncMergeScreen(local: local, cloud: cloud),
    ));
    return true;
  } finally {
    sync.resume();
  }
}

class SyncMergeScreen extends ConsumerStatefulWidget {
  const SyncMergeScreen({super.key, required this.local, required this.cloud});
  final DataSummary local;
  final DataSummary cloud;

  @override
  ConsumerState<SyncMergeScreen> createState() => _SyncMergeScreenState();
}

class _SyncMergeScreenState extends ConsumerState<SyncMergeScreen> {
  bool _merge = true;
  bool _busy = false;

  Future<void> _continue() async {
    if (!_merge) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          backgroundColor: AppColors.cream,
          title: Text('গেস্ট ডাটা মুছবেন?', style: AppFonts.heading(size: 22)),
          content: Text(
            'এই ফোনের ${bnDigits(widget.local.batches)}টি ব্যাচ ও ${bnDigits(widget.local.entries)}টি এন্ট্রি মুছে যাবে। ফেরত আনা যাবে না।',
            style: AppFonts.body(),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('না')),
            TextButton(
                onPressed: () => Navigator.pop(c, true),
                child: const Text('মুছে ফেলুন', style: TextStyle(color: AppColors.red))),
          ],
        ),
      );
      if (ok != true) return;
    }
    setState(() => _busy = true);
    final sync = ref.read(syncServiceProvider);
    if (_merge) {
      await sync.mergeGuestData(ref.read(farmRepoProvider).consolidate);
    } else {
      await sync.replaceWithCloud();
    }
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final l = widget.local;
    final c = widget.cloud;
    return PopScope(
      // A choice is required; going back would leave the data half-connected.
      canPop: false,
      child: Scaffold(
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
            children: [
              const Center(child: AppLogo(size: 30)),
              const SizedBox(height: 24),
              Center(
                child: Container(
                  width: 120,
                  height: 120,
                  decoration: const BoxDecoration(color: AppColors.greenLight, shape: BoxShape.circle),
                  child: const Icon(Icons.call_merge, size: 56, color: AppColors.green),
                ),
              ),
              const SizedBox(height: 18),
              Text('দুই জায়গায় ডাটা পাওয়া গেছে',
                  textAlign: TextAlign.center, style: AppFonts.heading(size: 26, weight: FontWeight.w800)),
              const SizedBox(height: 8),
              Text(
                'এই ফোনে গেস্ট হিসেবে দেওয়া ডাটা আছে, আবার আপনার Google অ্যাকাউন্টের ক্লাউডেও আগের ডাটা আছে।',
                textAlign: TextAlign.center,
                style: AppFonts.body(size: 15, color: AppColors.textSub),
              ),
              const SizedBox(height: 18),
              Row(children: [
                Expanded(
                  child: _Side(
                    icon: Icons.phone_android,
                    title: 'এই ফোনে',
                    batches: l.batches,
                    sub: '${bnDigits(l.entries)}টি এন্ট্রি',
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _Side(
                    icon: Icons.cloud_done_outlined,
                    title: 'ক্লাউডে',
                    batches: c.batches,
                    sub: '${bnDigits(c.entries)}টি এন্ট্রি${c.lastUpdated == null ? '' : ' · ${bnDateShort(c.lastUpdated!)}'}',
                    tinted: true,
                  ),
                ),
              ]),
              const SizedBox(height: 16),
              _Option(
                selected: _merge,
                title: 'দুটো মিলিয়ে নিন',
                sub: 'কোনো ডাটা হারাবে না, সব একসাথে থাকবে',
                recommended: true,
                onTap: () => setState(() => _merge = true),
              ),
              const SizedBox(height: 10),
              _Option(
                selected: !_merge,
                title: 'শুধু ক্লাউডেরটা রাখুন',
                sub: 'এই ফোনের গেস্ট ডাটা মুছে যাবে',
                danger: true,
                onTap: () => setState(() => _merge = false),
              ),
              const SizedBox(height: 28),
              KButton(
                label: _busy ? 'মেলানো হচ্ছে…' : 'চালিয়ে যান',
                trailingIcon: Icons.arrow_forward,
                onPressed: _busy ? null : _continue,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Side extends StatelessWidget {
  const _Side({required this.icon, required this.title, required this.batches, required this.sub, this.tinted = false});
  final IconData icon;
  final String title;
  final int batches;
  final String sub;
  final bool tinted;

  @override
  Widget build(BuildContext context) => KCard(
        style: tinted ? CardStyle.tinted : CardStyle.normal,
        child: Column(children: [
          Circ(icon: icon, tone: Tone.grey, size: 48),
          const SizedBox(height: 8),
          Text(title, style: AppFonts.heading(size: 20)),
          Text('${bnDigits(batches)}টি ব্যাচ', style: AppFonts.body(size: 14)),
          Text(sub, textAlign: TextAlign.center, style: AppFonts.muted(size: 12)),
        ]),
      );
}

class _Option extends StatelessWidget {
  const _Option({
    required this.selected,
    required this.title,
    required this.sub,
    required this.onTap,
    this.recommended = false,
    this.danger = false,
  });
  final bool selected;
  final String title;
  final String sub;
  final VoidCallback onTap;
  final bool recommended;
  final bool danger;

  @override
  Widget build(BuildContext context) => KCard(
        style: selected ? CardStyle.selected : CardStyle.normal,
        padding: const EdgeInsets.all(14),
        onTap: onTap,
        child: Row(children: [
          selected ? const Circ(icon: Icons.check, tone: Tone.dark, size: 30) : const Radio28(checked: false),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: AppFonts.heading(size: 18, color: AppColors.text)),
              Text(sub, style: AppFonts.body(size: 13, color: danger ? AppColors.red : AppColors.textSub)),
            ]),
          ),
          if (recommended) const Tag('ভালো'),
        ]),
      );
}
