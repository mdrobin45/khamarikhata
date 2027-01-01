import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/bn.dart';
import '../../data/sync/sync_service.dart';
import '../../state/providers.dart';
import '../../widgets/ui.dart';
import '../batches/batch_card.dart';

/// Home dashboard (design: Home.html).
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final farm = ref.watch(farmProvider).valueOrNull;
    final statsAsync = ref.watch(allBatchStatsProvider);
    final tasks = ref.watch(todayTasksProvider).valueOrNull ?? const [];
    final totals = ref.watch(monthTotalsProvider).valueOrNull;
    final eggs = ref.watch(eggStockProvider).valueOrNull;
    final feedKg = ref.watch(feedStockKgProvider).valueOrNull;
    final bagKg = ref.watch(sessionProvider).bagKg;

    final active = (statsAsync.valueOrNull ?? const []).where((s) => s.batch.isActive).toList();
    final hatches = ref.watch(hatchBatchesProvider).valueOrNull ?? const [];
    final runningHatches = hatches.where((h) => !h.isDone).toList();
    final showHatchery = (farm?.hasHatchery ?? false) || hatches.isNotEmpty;
    final showEggs = farm?.hasEggs ?? true;

    return Scaffold(
      body: SafeArea(
        child: RefreshIndicator(
          color: AppColors.green,
          onRefresh: () => ref.read(syncServiceProvider).syncNow(),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            children: [
              Row(children: [
                const Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: AppLogo(size: 26),
                  ),
                ),
                const _SyncIcon(),
                IconButton(
                  icon: const Icon(Icons.notifications_none, color: AppColors.green, size: 28),
                  onPressed: () => context.push(Routes.notifications),
                ),
              ]),
              const SizedBox(height: 4),
              Text('আসসালামু আলাইকুম', style: AppFonts.body(size: 15, color: AppColors.textSub)),
              const SizedBox(height: 6),
              if (farm != null)
                Align(
                  alignment: Alignment.centerLeft,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    decoration: BoxDecoration(
                        color: AppColors.greenLight, borderRadius: BorderRadius.circular(999)),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      const Icon(Icons.home_outlined, color: AppColors.green, size: 20),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(farm.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppFonts.heading(size: 17)),
                      ),
                    ]),
                  ),
                ),
              const SizedBox(height: 18),
              TitleRow(
                'চলমান ব্যাচ',
                action: active.isEmpty ? null : 'সব দেখুন',
                onAction: () => context.go(Routes.batches),
              ),
              const SizedBox(height: 8),
              if (statsAsync.isLoading && active.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: CircularProgressIndicator(color: AppColors.green)),
                )
              else if (active.isEmpty)
                KCard(
                  child: EmptyState(
                    asset: 'assets/svg/chick.svg',
                    title: 'এখনো কোনো ব্যাচ নেই',
                    message: 'প্রথম ব্যাচ খুলে হিসাব শুরু করুন',
                    action: KButton(
                      label: 'নতুন ব্যাচ খুলুন',
                      icon: Icons.add,
                      onPressed: () => context.push(Routes.newBatch),
                    ),
                  ),
                )
              else
                for (final s in active.take(4)) ...[
                  HomeBatchCard(stats: s, onTap: () => context.push(Routes.batch(s.batch.id))),
                  const SizedBox(height: 12),
                ],
              if (showHatchery) ...[
                KCard(
                  style: CardStyle.tinted,
                  padding: const EdgeInsets.all(12),
                  onTap: () => context.push(Routes.hatchery),
                  child: Row(children: [
                    const Svg('assets/svg/incubator.svg', size: 44),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('হ্যাচারি', style: AppFonts.heading(size: 19)),
                        Text(
                          runningHatches.isEmpty
                              ? 'মেশিনে এখন কোনো ডিম নেই'
                              : '${bnDigits(runningHatches.length)}টি হ্যাচ চলছে · মেশিনে ${bnNum(runningHatches.fold<int>(0, (s, h) => s + h.eggsInIncubator))} ডিম',
                          style: AppFonts.muted(size: 13),
                        ),
                      ]),
                    ),
                    const Icon(Icons.chevron_right, color: AppColors.text),
                  ]),
                ),
                const SizedBox(height: 4),
              ],
              if (tasks.isNotEmpty) ...[
                const SizedBox(height: 10),
                const TitleRow('আজকের কাজ'),
                const SizedBox(height: 8),
                KCard(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                  child: Column(children: [
                    for (var i = 0; i < tasks.length; i++) ...[
                      if (i > 0) const RowDivider(),
                      _TaskRow(
                        icon: switch (tasks[i].kind) {
                          TaskKind.vaccine => Icons.vaccines_outlined,
                          TaskKind.hatch => Icons.egg_alt_outlined,
                          TaskKind.entry => Icons.menu_book_outlined,
                        },
                        tone: tasks[i].kind == TaskKind.entry ? Tone.yellow : Tone.green,
                        text: tasks[i].text,
                        sub: tasks[i].sub,
                        overdue: tasks[i].overdue,
                        onTap: () => context.push(switch (tasks[i].kind) {
                          TaskKind.vaccine => Routes.vaccines(batchId: tasks[i].batchId),
                          TaskKind.hatch => Routes.hatch(tasks[i].batchId!),
                          TaskKind.entry => Routes.daily(batchId: tasks[i].batchId),
                        }),
                      ),
                    ],
                  ]),
                ),
              ],
              const SizedBox(height: 14),
              Row(children: [
                Expanded(
                  child: StatTile(
                    label: 'এই মাসের আয়',
                    value: bnTaka(totals?.income ?? 0),
                    asset: 'assets/svg/coins-g.svg',
                    valueColor: AppColors.green,
                    onTap: () => context.go(Routes.accounts),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: StatTile(
                    label: 'এই মাসের খরচ',
                    value: bnTaka(totals?.expense ?? 0),
                    asset: 'assets/svg/coins-r.svg',
                    tone: TileTone.red,
                    valueColor: AppColors.redDark,
                    onTap: () => context.go(Routes.accounts),
                  ),
                ),
              ]),
              const SizedBox(height: 10),
              Row(children: [
                if (showEggs) ...[
                  Expanded(
                    child: StatTile(
                      label: 'ডিমের স্টক',
                      value: '${bnNum(eggs ?? 0)} পিস',
                      asset: 'assets/svg/eggs.svg',
                      tone: TileTone.yellow,
                      onTap: () => context.push(Routes.eggStock),
                    ),
                  ),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  child: StatTile(
                    label: 'খাবারের স্টক',
                    value: '~${bnNum(((feedKg ?? 0) / bagKg).floor())} বস্তা',
                    asset: 'assets/svg/sack.svg',
                    tone: TileTone.white,
                    onTap: () => context.push(Routes.feedStock),
                  ),
                ),
              ]),
            ],
          ),
        ),
      ),
    );
  }
}

class _TaskRow extends StatelessWidget {
  const _TaskRow({
    required this.icon,
    required this.tone,
    required this.text,
    required this.onTap,
    this.sub,
    this.overdue = false,
  });
  final IconData icon;
  final Tone tone;
  final String text;
  final String? sub;
  final bool overdue;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(children: [
          Sq(icon: icon, tone: tone, size: 44),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(text,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppFonts.body(size: 15, weight: FontWeight.w600, height: 1.3)),
              if (sub != null)
                Text(sub!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppFonts.body(
                        size: 13,
                        weight: overdue ? FontWeight.w600 : FontWeight.w400,
                        color: overdue ? AppColors.redDark : AppColors.textMuted,
                        height: 1.3)),
            ]),
          ),
          const Icon(Icons.chevron_right, color: AppColors.text),
        ]),
      ),
    );
  }
}

/// Cloud icon in the header showing sync state.
class _SyncIcon extends ConsumerWidget {
  const _SyncIcon();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(syncStateProvider).valueOrNull;
    final (IconData icon, String tip) = switch (s?.phase) {
      SyncPhase.idle => (Icons.cloud_done_outlined, 'সিঙ্ক হয়েছে'),
      SyncPhase.syncing => (Icons.cloud_sync_outlined, 'সিঙ্ক হচ্ছে…'),
      SyncPhase.offline => (Icons.cloud_off_outlined, 'অফলাইন'),
      SyncPhase.error => (Icons.cloud_off_outlined, 'সিঙ্ক হয়নি'),
      SyncPhase.guest || null => (Icons.phone_android, 'গেস্ট: শুধু এই ফোনে'),
    };
    return IconButton(
      tooltip: tip,
      icon: Icon(icon, color: AppColors.green, size: 28),
      onPressed: () => showToast(
          context,
          s != null && s.pending > 0 && s.phase != SyncPhase.guest
              ? '$tip · ${bnNum(s.pending)}টি এন্ট্রি অপেক্ষমাণ'
              : tip),
    );
  }
}
