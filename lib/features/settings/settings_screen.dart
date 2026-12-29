import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/bn.dart';
import '../../data/auth/auth_service.dart';
import '../../data/sync/sync_service.dart';
import '../../state/providers.dart';
import '../../widgets/ui.dart';
import '../onboarding/sync_merge_screen.dart';

/// "আরও" tab: account, sync, farm settings, other sections
/// (design: Settings.html, LogoutWarn.html).
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  Future<void> _signIn(BuildContext context, WidgetRef ref) async {
    try {
      final ok = await signInAndConnect(context, ref);
      if (ok && context.mounted) showToast(context, 'লগইন হয়েছে, ডাটা ক্লাউডের সাথে মিলছে');
    } on AuthUnavailable {
      if (context.mounted) showToast(context, 'Google লগইন এখনো চালু হয়নি');
    } catch (_) {
      if (context.mounted) showToast(context, 'লগইন হয়নি, আবার চেষ্টা করুন');
    }
  }

  Future<void> _logout(BuildContext context, WidgetRef ref) async {
    final pending = await ref.read(databaseProvider).pendingCount();
    if (!context.mounted) return;
    final choice = await showDialog<String>(
      context: context,
      builder: (c) => _LogoutDialog(pending: pending),
    );
    if (choice == null) return;
    await ref.read(authServiceProvider).signOut();
    await ref.read(syncServiceProvider).onSignedOut();
    final session = ref.read(sessionProvider);
    if (choice == 'clear') {
      await ref.read(databaseProvider).clearAll();
      await session.reset();
    } else {
      await session.setMode(LoginMode.guest);
    }
  }

  /// Deletes the cloud data and the Google-linked account. The records on
  /// this phone stay and the app continues in guest mode.
  Future<void> _deleteAccount(BuildContext context, WidgetRef ref) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: AppColors.cream,
        title: Text('অ্যাকাউন্ট মুছবেন?', style: AppFonts.heading(size: 22, color: AppColors.red)),
        content: Text(
          'ক্লাউডে রাখা আপনার সব হিসাব ও অ্যাকাউন্ট স্থায়ীভাবে মুছে যাবে, ফেরত আনা যাবে না। '
          'এই ফোনের হিসাব গেস্ট হিসেবে থেকে যাবে।',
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
    try {
      await ref.read(syncServiceProvider).deleteCloudData();
      final done = await ref.read(authServiceProvider).deleteAccount();
      if (!done) {
        if (context.mounted) showToast(context, 'ক্লাউডের ডাটা মুছেছে, অ্যাকাউন্ট মোছা বাতিল হয়েছে');
        return;
      }
      await ref.read(syncServiceProvider).onSignedOut();
      await ref.read(sessionProvider).setMode(LoginMode.guest);
      if (context.mounted) showToast(context, 'অ্যাকাউন্ট মুছে ফেলা হয়েছে');
    } catch (_) {
      if (context.mounted) showToast(context, 'মোছা যায়নি। ইন্টারনেট সংযোগ দেখে আবার চেষ্টা করুন।');
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authServiceProvider);
    final session = ref.watch(sessionProvider);
    final farm = ref.watch(farmProvider).valueOrNull;
    final sync = ref.watch(syncStateProvider).valueOrNull;
    final user = auth.user;

    final syncText = switch (sync?.phase) {
      SyncPhase.idle => sync?.lastSyncAt == null
          ? 'সিঙ্ক হয়েছে'
          : 'শেষ সিঙ্ক: ${bnRelativeDay(sync!.lastSyncAt!)} ${bnDigits(sync.lastSyncAt!.hour.toString().padLeft(2, '0'))}:${bnDigits(sync.lastSyncAt!.minute.toString().padLeft(2, '0'))}',
      SyncPhase.syncing => 'সিঙ্ক হচ্ছে…',
      SyncPhase.offline => 'অফলাইন · ${bnNum(sync?.pending ?? 0)}টি অপেক্ষমাণ',
      SyncPhase.error => 'সিঙ্ক হয়নি · আবার চেষ্টা করুন',
      _ => 'গেস্ট: ডাটা শুধু এই ফোনে',
    };

    Widget item(IconData icon, String title, {String? sub, VoidCallback? onTap, Widget? trailing}) =>
        InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Row(children: [
              Sq(icon: icon, size: 44),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title, style: AppFonts.body(size: 16, weight: FontWeight.w600)),
                  if (sub != null) Text(sub, style: AppFonts.muted(size: 13)),
                ]),
              ),
              trailing ?? const Icon(Icons.chevron_right, color: AppColors.textSub),
            ]),
          ),
        );

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            Text('সেটিংস', style: AppFonts.heading(size: 30, weight: FontWeight.w800)),
            const SizedBox(height: 10),

            // Account and sync
            KCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  CircleAvatar(
                    radius: 26,
                    backgroundColor: AppColors.green,
                    child: Text(
                      (farm?.ownerName?.isNotEmpty ?? false) ? farm!.ownerName!.characters.first : 'খ',
                      style: AppFonts.heading(size: 22, color: Colors.white),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(farm?.ownerName ?? farm?.name ?? 'খামারি',
                          style: AppFonts.heading(size: 20, color: AppColors.text)),
                      Text(user != null ? 'Google: ${user.email ?? ''}' : 'গেস্ট মোড',
                          maxLines: 1, overflow: TextOverflow.ellipsis, style: AppFonts.muted(size: 14)),
                    ]),
                  ),
                ]),
                const SizedBox(height: 12),
                Row(children: [
                  Icon(user != null ? Icons.cloud_done_outlined : Icons.phone_android,
                      color: AppColors.greenMid, size: 20),
                  const SizedBox(width: 8),
                  Expanded(child: Text(syncText, style: AppFonts.body(size: 14))),
                  if (user != null)
                    KButton(
                      label: 'এখনই সিঙ্ক',
                      small: true,
                      style: BtnStyle.light,
                      onPressed: () => ref.read(syncServiceProvider).syncNow(),
                    ),
                ]),
                if (user == null && session.mode != LoginMode.google) ...[
                  const SizedBox(height: 12),
                  KButton(
                    label: 'Google দিয়ে লগইন করে ব্যাকআপ নিন',
                    small: true,
                    icon: Icons.cloud_upload_outlined,
                    onPressed: () => _signIn(context, ref),
                  ),
                ],
              ]),
            ),
            const SizedBox(height: 14),

            const SectionHeader('খামার', icon: Icons.home_work_outlined),
            KCard(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
              child: Column(children: [
                item(Icons.badge_outlined, 'খামারের তথ্য', sub: farm?.name, onTap: () => context.push(Routes.editFarm)),
                const RowDivider(),
                item(Icons.flutter_dash, 'কী পালন করেন',
                    sub: farm == null
                        ? null
                        : [
                            ...farm.birds.map((b) => b.shortLabel),
                            if (farm.hasHatchery) 'হ্যাচারি',
                          ].join(', '),
                    onTap: () => context.push(Routes.editBirds)),
                const RowDivider(),
                item(Icons.handshake_outlined, 'ব্যবসার ধরন',
                    sub: farm?.business.label, onTap: () => context.push(Routes.editBusiness)),
              ]),
            ),
            const SizedBox(height: 14),

            const SectionHeader('হিসাবের সেটিং', icon: Icons.tune),
            KCard(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
              child: Column(children: [
                item(Icons.shopping_bag_outlined, 'বস্তার ওজন',
                    sub: '${bnNum(session.bagKg)} কেজি', onTap: () => _editBagKg(context, ref)),
              ]),
            ),
            const SizedBox(height: 14),

            const SectionHeader('অন্যান্য অংশ', icon: Icons.apps),
            KCard(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
              child: Column(children: [
                if (farm?.hasHatchery ?? false) ...[
                  item(Icons.egg_alt_outlined, 'হ্যাচারি', onTap: () => context.push(Routes.hatchery)),
                  const RowDivider(),
                ],
                if (farm?.hasEggs ?? true) ...[
                  item(Icons.egg_outlined, 'ডিমের স্টক', onTap: () => context.push(Routes.eggStock)),
                  const RowDivider(),
                ],
                item(Icons.inventory_2_outlined, 'খাবারের স্টক',
                    onTap: () => context.push(Routes.feedStock)),
                const RowDivider(),
                item(Icons.vaccines_outlined, 'ভ্যাকসিন ও ঔষধ', onTap: () => context.push(Routes.vaccines())),
                const RowDivider(),
                item(Icons.insert_chart_outlined, 'রিপোর্ট', onTap: () => context.push(Routes.reports)),
                const RowDivider(),
                item(Icons.save_alt, 'ব্যাকআপ ফাইল',
                    trailing: const Tag('পরের ভার্সনে', tone: Tone.grey)),
              ]),
            ),
            const SizedBox(height: 18),
            if (user != null) ...[
              KButton(label: 'লগআউট', style: BtnStyle.danger, icon: Icons.logout, onPressed: () => _logout(context, ref)),
              const SizedBox(height: 6),
              TextButton(
                onPressed: () => _deleteAccount(context, ref),
                child: Text('অ্যাকাউন্ট ও ক্লাউডের ডাটা মুছুন', style: AppFonts.body(size: 14, color: AppColors.red)),
              ),
            ],
            const SizedBox(height: 14),
            Center(child: Text('খামারি খাতা · ভার্সন ১.০', style: AppFonts.muted(size: 13))),
          ],
        ),
      ),
    );
  }

  Future<void> _editBagKg(BuildContext context, WidgetRef ref) async {
    final ctrl = TextEditingController(text: ref.read(sessionProvider).bagKg.toStringAsFixed(0));
    final kg = await showDialog<double>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: AppColors.cream,
        title: Text('এক বস্তায় কত কেজি?', style: AppFonts.heading(size: 22)),
        content: KInput(controller: ctrl, number: true, suffix: 'কেজি', autofocus: true),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('বাতিল')),
          TextButton(onPressed: () => Navigator.pop(c, parseBnNum(ctrl.text)), child: const Text('সেভ')),
        ],
      ),
    );
    ctrl.dispose();
    if (kg != null && kg > 0) await ref.read(sessionProvider).setBagKg(kg);
  }
}

/// Logout warning (design: LogoutWarn.html). Pops 'keep' or 'clear'.
class _LogoutDialog extends StatelessWidget {
  const _LogoutDialog({required this.pending});
  final int pending;

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: AppColors.cream,
      insetPadding: const EdgeInsets.symmetric(horizontal: 18),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Center(child: Circ(icon: Icons.logout, tone: Tone.red, size: 64)),
          const SizedBox(height: 12),
          Text('লগআউট করবেন?', textAlign: TextAlign.center, style: AppFonts.heading(size: 24, weight: FontWeight.w800)),
          const SizedBox(height: 8),
          if (pending > 0)
            KCard(
              style: CardStyle.red,
              padding: const EdgeInsets.all(12),
              child: Text(
                '${bnNum(pending)}টি এন্ট্রি এখনো ক্লাউডে ওঠেনি। এখন লগআউট করলে সেগুলো শুধু এই ফোনে থাকবে।',
                style: AppFonts.body(size: 15, color: AppColors.redDark),
              ),
            )
          else
            Text('আপনার সব ডাটা ক্লাউডে সংরক্ষিত আছে।',
                textAlign: TextAlign.center, style: AppFonts.body(size: 15, color: AppColors.textSub)),
          const SizedBox(height: 14),
          KButton(
            label: 'লগআউট, ফোনে ডাটা রাখুন',
            style: BtnStyle.outline,
            onPressed: () => Navigator.pop(context, 'keep'),
          ),
          const SizedBox(height: 10),
          KButton(
            label: 'লগআউট, ফোনের ডাটা মুছুন',
            style: BtnStyle.danger,
            onPressed: pending > 0 ? null : () => Navigator.pop(context, 'clear'),
          ),
          const SizedBox(height: 6),
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('বাতিল', style: AppFonts.body(weight: FontWeight.w600, color: AppColors.green)),
          ),
        ]),
      ),
    );
  }
}
