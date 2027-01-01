import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/bn.dart';
import '../../data/models/models.dart';
import '../../state/providers.dart';
import '../../widgets/ui.dart';
import '../stock/feed_stock_screen.dart' show lowFeedDays;

class _Item {
  const _Item(this.date, this.icon, this.tone, this.title, this.sub, this.route);
  final DateTime date;
  final IconData icon;
  final Tone tone;
  final String title;
  final String sub;
  final String route;
}

/// What needs doing today and in the coming week: vaccines, hatchery steps,
/// missing daily entries and low feed. The same things the phone reminds of.
class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({super.key});

  static const days = 7;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = dateOnly(DateTime.now());
    final end = today.add(const Duration(days: days));
    final batches = ref.watch(batchesProvider).valueOrNull ?? const <Batch>[];
    final active = {for (final b in batches.where((b) => b.isActive)) b.id: b};
    final vaccines = ref.watch(allVaccinationsProvider).valueOrNull ?? const <Vaccination>[];
    final hatches = ref.watch(hatchBatchesProvider).valueOrNull ?? const <HatchBatch>[];
    final tasks = ref.watch(todayTasksProvider).valueOrNull ?? const <TodayTask>[];
    final feed = ref.watch(feedStockSummaryProvider).valueOrNull;

    final items = <_Item>[
      for (final v in vaccines)
        if (v.isPending && active.containsKey(v.batchId) && v.dueDate.isBefore(end))
          _Item(
            v.dueDate,
            Icons.vaccines_outlined,
            v.isOverdue(today) ? Tone.red : (isSameDay(v.dueDate, today) ? Tone.yellow : Tone.green),
            'ভ্যাকসিন: ${v.name}',
            '${active[v.batchId]!.name}${v.method == null ? '' : ' · ${v.method}'}',
            Routes.vaccines(batchId: v.batchId),
          ),
      for (final h in hatches)
        if (h.nextStepDue != null && h.nextStepDue!.isBefore(end))
          _Item(
            h.nextStepDue!,
            Icons.egg_alt_outlined,
            h.nextStepDue!.isBefore(today) ? Tone.red : (isSameDay(h.nextStepDue!, today) ? Tone.yellow : Tone.green),
            '${hatchStepLabel(h.nextStep)}: ${h.name}',
            '${h.species.label} · মেশিনে ${bnDigits(h.eggsInIncubator)}টি ডিম',
            Routes.hatch(h.id),
          ),
      for (final t in tasks.where((t) => t.kind == TaskKind.entry))
        _Item(today, Icons.menu_book_outlined, Tone.yellow, t.text, t.sub ?? 'দৈনিক এন্ট্রি',
            Routes.daily(batchId: t.batchId)),
      if (feed != null && feed.daysLeft != null && feed.daysLeft! < lowFeedDays)
        _Item(
          today,
          Icons.inventory_2_outlined,
          Tone.red,
          feed.daysLeft! <= 0 ? 'খাবারের স্টক শেষ' : 'খাবার ~${bnDigits(feed.daysLeft!.floor())} দিনের আছে',
          'খাবার কিনে স্টকে যোগ করুন',
          Routes.feedStock,
        ),
    ]..sort((a, b) => a.date.compareTo(b.date));

    return Scaffold(
      appBar: const GreenBar(title: 'নোটিফিকেশন'),
      body: items.isEmpty
          ? const Center(
              child: EmptyState(
                asset: 'assets/svg/leaf.svg',
                title: 'সব কাজ ঠিকঠাক',
                message: 'আগামী ৭ দিনে কোনো ভ্যাকসিন বা হ্যাচারির কাজ নেই',
              ),
            )
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                for (var i = 0; i < items.length; i++) ...[
                  if (i == 0 || !isSameDay(_bucket(items[i - 1].date, today), _bucket(items[i].date, today)))
                    Padding(
                      padding: EdgeInsets.only(top: i == 0 ? 0 : 14, bottom: 8),
                      child: Text(
                        items[i].date.isBefore(today) ? 'দেরি হয়েছে' : bnDayHeader(items[i].date),
                        style: AppFonts.heading(size: 18, color: AppColors.text),
                      ),
                    ),
                  KCard(
                    padding: const EdgeInsets.all(12),
                    style: items[i].tone == Tone.red ? CardStyle.red : CardStyle.normal,
                    onTap: () => context.push(items[i].route),
                    child: Row(children: [
                      Sq(icon: items[i].icon, tone: items[i].tone),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(items[i].title, style: AppFonts.body(size: 15, weight: FontWeight.w700)),
                          Text(items[i].sub,
                              maxLines: 2, overflow: TextOverflow.ellipsis, style: AppFonts.muted(size: 13)),
                        ]),
                      ),
                      const Icon(Icons.chevron_right, color: AppColors.text),
                    ]),
                  ),
                  const SizedBox(height: 8),
                ],
              ],
            ),
    );
  }

  /// Late items share one heading.
  static DateTime _bucket(DateTime d, DateTime today) => d.isBefore(today) ? DateTime(1970) : dateOnly(d);
}
