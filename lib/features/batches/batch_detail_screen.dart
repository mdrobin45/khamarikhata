import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/bn.dart';
import '../../core/calc.dart';
import '../../core/domain.dart';
import '../../data/models/models.dart';
import '../../state/providers.dart';
import '../../widgets/ui.dart';
import '../finance/accounts_screen.dart';
import '../vaccines/vaccine_sheets.dart';
import 'close_batch_sheet.dart';
import 'batch_card.dart';

enum _Tab { daily, expense, income, vaccine }

/// Batch detail (designs: BatchDetail.html, BatchDetailLayer.html,
/// ContractBatch.html). Sections adapt to the bird type and business mode.
class BatchDetailScreen extends ConsumerStatefulWidget {
  const BatchDetailScreen({super.key, required this.batchId});
  final String batchId;

  @override
  ConsumerState<BatchDetailScreen> createState() => _BatchDetailScreenState();
}

class _BatchDetailScreenState extends ConsumerState<BatchDetailScreen> {
  _Tab _tab = _Tab.daily;
  bool _showAllLogs = false;

  Future<void> _menu(String action, Batch batch) async {
    final repo = ref.read(batchRepoProvider);
    if (action == 'expense') {
      context.push(Routes.expense(batchId: batch.id));
    } else if (action == 'close') {
      final stats = await ref.read(batchStatsProvider(batch.id).future);
      if (stats == null || !mounted) return;
      final closed = await showCloseBatchSheet(context, stats: stats);
      if (closed && mounted) showToast(context, 'ব্যাচ বন্ধ হয়েছে');
    } else if (action == 'reopen') {
      await repo.reopen(batch);
      if (mounted) showToast(context, 'ব্যাচ আবার খোলা হয়েছে');
    } else if (action == 'delete') {
      final ok =
          await _confirm('ব্যাচ মুছে ফেলবেন?', '${batch.name} এবং এর হিসাব তালিকা থেকে সরে যাবে।');
      if (!ok) return;
      await repo.delete(batch.id);
      if (mounted) context.pop();
    }
  }

  Future<bool> _confirm(String title, String body) async {
    final r = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: AppColors.cream,
        title: Text(title, style: AppFonts.heading(size: 22)),
        content: Text(body, style: AppFonts.body()),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('না')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('হ্যাঁ')),
        ],
      ),
    );
    return r ?? false;
  }

  @override
  Widget build(BuildContext context) {
    final statsAsync = ref.watch(batchStatsProvider(widget.batchId));
    final stats = statsAsync.valueOrNull;

    if (stats == null) {
      return Scaffold(
        appBar: const GreenBar(title: 'ব্যাচ'),
        body: Center(
          child: statsAsync.isLoading
              ? const CircularProgressIndicator(color: AppColors.green)
              : const EmptyState(asset: 'assets/svg/barn.svg', title: 'ব্যাচটি পাওয়া যায়নি'),
        ),
      );
    }

    final b = stats.batch;
    final logs = ref.watch(batchLogsProvider(b.id)).valueOrNull ?? const <DailyLog>[];
    final expenses = ref.watch(batchExpensesProvider(b.id)).valueOrNull ?? const <Expense>[];
    final incomes = ref.watch(batchIncomesProvider(b.id)).valueOrNull ?? const <Income>[];
    final vaccines = ref.watch(batchVaccinationsProvider(b.id)).valueOrNull ?? const <Vaccination>[];
    final bagKg = ref.watch(sessionProvider).bagKg;
    final isLayerLike = b.birdType.eggs;

    return Scaffold(
      appBar: GreenBar(
        title: b.name,
        actions: [
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_horiz, color: Colors.white, size: 30),
            color: AppColors.paper,
            onSelected: (a) => _menu(a, b),
            itemBuilder: (_) => [
              const PopupMenuItem(value: 'expense', child: Text('খরচ যোগ করুন')),
              if (b.isActive)
                const PopupMenuItem(value: 'close', child: Text('ব্যাচ বন্ধ করুন'))
              else
                const PopupMenuItem(value: 'reopen', child: Text('আবার খুলুন')),
              const PopupMenuItem(
                  value: 'delete', child: Text('ব্যাচ মুছুন', style: TextStyle(color: AppColors.red))),
            ],
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _HeaderCard(stats: stats),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
              child: StatTile(
                label: 'বয়স',
                icon: Icons.schedule,
                tone: TileTone.white,
                value: bnAge(b.ageDays()),
                sub: bnAgeDetail(b.ageDays()),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: StatTile(
                label: 'জীবিত',
                icon: Icons.flutter_dash,
                tone: TileTone.white,
                value: bnNum(stats.alive),
                sub: b.bonusCount > 0
                    ? 'শুরু ${bnNum(b.initialCount)} + ${bnNum(b.bonusCount)} বোনাস'
                    : 'শুরু ${bnNum(b.initialCount)}',
              ),
            ),
          ]),
          const SizedBox(height: 12),
          if (b.isContract) _ContractMoneyCard(stats: stats) else _MoneyCard(stats: stats),
          const SizedBox(height: 14),
          const SectionHeader('ব্যাচের অবস্থা', icon: Icons.bar_chart),
          const SizedBox(height: 10),
          _MetricsGrid(stats: stats, bagKg: bagKg),
          if (isLayerLike) ...[
            const SizedBox(height: 14),
            _EggCard(
              stats: stats,
              logs: logs,
              stock: ref.watch(eggStockSummaryProvider(b.id)).valueOrNull?.stock ?? stats.eggStock,
            ),
          ],
          if (b.birdType == BirdType.layer) ...[
            const SizedBox(height: 14),
            _LayerStageCard(batch: b),
          ],
          const SizedBox(height: 14),
          _VaccineSummaryCard(
            vaccines: vaccines,
            onTap: () => context.push(Routes.vaccines(batchId: b.id)),
          ),
          const SizedBox(height: 14),
          Segmented<_Tab>(
            options: _Tab.values,
            square: true,
            height: 46,
            labelOf: (t) => switch (t) {
              _Tab.daily => 'দৈনিক',
              _Tab.expense => 'খরচ',
              _Tab.income => 'আয়',
              _Tab.vaccine => 'ভ্যাকসিন',
            },
            selected: _tab,
            onChanged: (t) => setState(() => _tab = t),
          ),
          const SizedBox(height: 10),
          switch (_tab) {
            _Tab.daily => _DailyTable(
                logs: _showAllLogs ? logs : logs.take(7).toList(),
                showEggs: isLayerLike,
                showWeight: b.birdType.meat,
                hasMore: !_showAllLogs && logs.length > 7,
                onMore: () => setState(() => _showAllLogs = true),
                onTap: (l) => context.push(Routes.daily(batchId: b.id, date: l.date)),
              ),
            _Tab.expense => _LedgerList(
                entries: [for (final e in expenses) LedgerEntry.expense(e, b.name)],
                empty: 'এখনো কোনো খরচ নেই',
              ),
            _Tab.income => _LedgerList(
                entries: [for (final i in incomes) LedgerEntry.income(i, b.name)],
                empty: 'এখনো কোনো আয় নেই',
              ),
            _Tab.vaccine => _VaccineList(
                vaccines: vaccines,
                onTap: (v) => showVaccineDoneSheet(context, vaccine: v, batch: b),
                onAll: () => context.push(Routes.vaccines(batchId: b.id)),
              ),
          },
          const SizedBox(height: 8),
        ],
      ),
      bottomNavigationBar: !b.isActive
          ? null
          : FootBar(children: [
              KButton(
                label: 'দৈনিক এন্ট্রি',
                icon: Icons.add,
                onPressed: () => context.push(Routes.daily(batchId: b.id)),
              ),
              KButton(
                label: b.isContract
                    ? 'পেমেন্ট / বিক্রি'
                    : (isLayerLike && stats.eggsCollected > 0 ? 'ডিম বিক্রি' : 'বিক্রি যোগ'),
                style: BtnStyle.outline,
                onPressed: () => context.push(Routes.income(
                  batchId: b.id,
                  category: b.isContract
                      ? IncomeCategory.companyPayment
                      : (isLayerLike && stats.eggsCollected > 0 ? IncomeCategory.eggs : IncomeCategory.birds),
                )),
              ),
            ]),
    );
  }
}

// ---------------------------------------------------------------------------

class _HeaderCard extends StatelessWidget {
  const _HeaderCard({required this.stats});
  final BatchStats stats;

  @override
  Widget build(BuildContext context) {
    final b = stats.batch;
    final tag = batchStatusTag(stats);
    final line = [if (b.breed != null) b.breed!, if (b.shed != null) b.shed!].join(' · ');
    return KCard(
      child: Row(children: [
        PicTile(b.birdType.asset, size: 92),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (line.isNotEmpty) Text(line, style: AppFonts.muted(size: 14)),
            const SizedBox(height: 6),
            Wrap(spacing: 6, runSpacing: 6, children: [
              Tag(
                b.isContract
                    ? 'চুক্তি${b.companyName != null ? ': ${b.companyName}' : ''}'
                    : 'নিজের টাকায়',
                tone: b.isContract ? Tone.blue : Tone.green,
              ),
              Tag(tag.text, tone: toneOf(tag.tone)),
            ]),
            const SizedBox(height: 6),
            Row(children: [
              const Icon(Icons.calendar_today_outlined, size: 18, color: AppColors.textSub),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  b.closedAt == null
                      ? 'শুরু ${bnDate(b.startDate)}'
                      : '${bnDate(b.startDate, withYear: false)} – ${bnDate(b.closedAt!)}',
                  style: AppFonts.body(size: 14),
                ),
              ),
            ]),
          ]),
        ),
      ]),
    );
  }
}

class _MoneyCard extends StatelessWidget {
  const _MoneyCard({required this.stats});
  final BatchStats stats;

  @override
  Widget build(BuildContext context) {
    final p = stats.profit;
    final soldAll = stats.alive == 0;
    return KCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _moneyRow('assets/svg/coins-r.svg', 'মোট খরচ', bnTaka(stats.ownCost), AppColors.redDark),
        const RowDivider(),
        _moneyRow('assets/svg/coins-g.svg', 'মোট আয়', bnTaka(stats.income), AppColors.green),
        const RowDivider(),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(
            child: Text(p >= 0 ? 'বর্তমান লাভ' : 'বর্তমান লোকসান',
                style: AppFonts.heading(size: 21, color: AppColors.text)),
          ),
          Text(bnTaka(p, signed: true),
              style: AppFonts.number(size: 28, color: p >= 0 ? AppColors.green : AppColors.red)),
        ]),
        if (!soldAll && stats.batch.isActive) ...[
          const SizedBox(height: 6),
          Text('বাকি ${bnNum(stats.alive)}টি পাখি এখনো বিক্রি হয়নি, বিক্রি হলে হিসাব বদলাবে',
              style: AppFonts.muted(size: 13)),
        ],
      ]),
    );
  }
}

Widget _moneyRow(String asset, String label, String value, Color color) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(children: [
        Svg(asset, size: 36),
        const SizedBox(width: 12),
        Expanded(child: Text(label, style: AppFonts.body(size: 17, weight: FontWeight.w500))),
        Text(value, style: AppFonts.number(size: 24, color: color)),
      ]),
    );

/// Contract batches: own costs, company-supplied items, company payment.
class _ContractMoneyCard extends StatelessWidget {
  const _ContractMoneyCard({required this.stats});
  final BatchStats stats;

  @override
  Widget build(BuildContext context) {
    final paid = stats.income > 0;
    return Column(children: [
      KCard(
        style: CardStyle.tinted,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Icon(Icons.handshake_outlined, color: AppColors.blueTagText),
            const SizedBox(width: 8),
            Expanded(child: Text('কোম্পানি দিয়েছে', style: AppFonts.heading(size: 20))),
            const Tag('আপনার খরচে যোগ হয় না', tone: Tone.blue),
          ]),
          const SizedBox(height: 8),
          Text(
            'খাবার: ${bnNum(stats.companyFeedKg)} কেজি · খাওয়ানো ${bnNum(stats.feedKg)} কেজি',
            style: AppFonts.body(size: 15),
          ),
          if (stats.companyCost > 0)
            Text('কোম্পানির খরচ (রেকর্ড): ${bnTaka(stats.companyCost)}', style: AppFonts.muted(size: 14)),
        ]),
      ),
      const SizedBox(height: 12),
      KCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _moneyRow('assets/svg/coins-r.svg', 'আপনার নিজের খরচ', bnTaka(stats.ownCost), AppColors.redDark),
          const RowDivider(),
          _moneyRow('assets/svg/handshake.svg', 'কোম্পানির পেমেন্ট',
              paid ? bnTaka(stats.income) : 'এখনো পাননি', paid ? AppColors.green : AppColors.textMuted),
          const RowDivider(),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(child: Text('আপনার লাভ', style: AppFonts.heading(size: 21, color: AppColors.text))),
            Text(paid ? bnTaka(stats.profit, signed: true) : '—',
                style: AppFonts.number(
                    size: 28, color: stats.profit >= 0 ? AppColors.green : AppColors.red)),
          ]),
          const SizedBox(height: 6),
          Text('লাভ = কোম্পানির পেমেন্ট − নিজের খরচ', style: AppFonts.muted(size: 13)),
        ]),
      ),
    ]);
  }
}

class _MetricsGrid extends StatelessWidget {
  const _MetricsGrid({required this.stats, required this.bagKg});
  final BatchStats stats;
  final double bagKg;

  @override
  Widget build(BuildContext context) {
    final b = stats.batch;
    final fcr = stats.fcr;
    final boxes = <Widget>[
      MetricBox(
        value: bnNum(stats.deaths),
        label: 'মৃত্যু (${bnPercent(stats.mortalityPct, decimals: 2)})',
        tone: TileTone.red,
      ),
      if (b.birdType.fcr)
        MetricBox(value: fcr == null ? '—' : bnNum(fcr, decimals: 2), label: 'FCR'),
      if (b.birdType.meat)
        MetricBox(
          value: stats.latestAvgWeightG == null ? '—' : bnNum(stats.latestAvgWeightG! / 1000, decimals: 2),
          unit: stats.latestAvgWeightG == null ? null : 'কেজি',
          label: 'গড় ওজন',
        ),
      MetricBox(
        value: bnNum(stats.feedKg),
        label: 'খাবার কেজি · ${bnNum(stats.feedKg / bagKg, decimals: 0)} বস্তা',
        tone: TileTone.yellow,
      ),
      MetricBox(
        value: bnNum(stats.birdsSold),
        label: stats.weightSoldKg > 0 ? 'বিক্রি (${bnNum(stats.weightSoldKg)} কেজি)' : 'বিক্রি',
        tone: TileTone.white,
      ),
      MetricBox(value: bnNum(stats.culls), label: 'বাতিল', tone: TileTone.white),
    ];
    return GridView.count(
      crossAxisCount: 3,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 8,
      crossAxisSpacing: 8,
      childAspectRatio: 1.25,
      children: boxes,
    );
  }
}

class _EggCard extends StatelessWidget {
  const _EggCard({required this.stats, required this.logs, required this.stock});
  final BatchStats stats;
  final List<DailyLog> logs;

  /// Eggs of this batch in stock, including own use and corrections.
  final int stock;

  @override
  Widget build(BuildContext context) {
    final last7 = logs.take(7).toList().reversed.toList();
    final maxEggs = last7.fold<int>(0, (m, l) => l.eggsCollected > m ? l.eggsCollected : m);
    final pct = stats.eggProductionPct;
    return KCard(
      style: CardStyle.normal,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Svg('assets/svg/eggs.svg', size: 40),
          const SizedBox(width: 10),
          Expanded(child: Text('ডিম উৎপাদন', style: AppFonts.heading(size: 22))),
          if (pct != null) Tag('আজ ${bnPercent(pct)}', tone: Tone.dark),
        ]),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: MetricBox(value: bnNum(stats.todayEggs), label: 'আজকের ডিম', tone: TileTone.yellow)),
          const SizedBox(width: 8),
          Expanded(
            child: MetricBox(
              value: bnNum(stats.todayLog?.eggsBroken ?? 0),
              label: 'ভাঙা / নষ্ট',
              tone: TileTone.red,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: MetricBox(
              value: bnNum(stock),
              label: 'স্টকে',
              tone: TileTone.white,
            ),
          ),
        ]),
        if (last7.length >= 2 && maxEggs > 0) ...[
          const SizedBox(height: 14),
          SizedBox(
            height: 110,
            child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              for (final l in last7)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                      Text(bnNum(l.eggsCollected), style: AppFonts.body(size: 11, weight: FontWeight.w600)),
                      const SizedBox(height: 2),
                      Container(
                        height: 60 * l.eggsCollected / maxEggs + 4,
                        decoration: BoxDecoration(
                          color: AppColors.greenBright,
                          borderRadius: BorderRadius.circular(6),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(bnDigits(l.date.day), style: AppFonts.muted(size: 12)),
                    ]),
                  ),
                ),
            ]),
          ),
          Text('গত ${bnDigits(last7.length)} দিন (পিস)', style: AppFonts.muted(size: 13)),
        ],
        const SizedBox(height: 10),
        Row(children: [
          Expanded(
            child: MetricBox(
              value: stats.costPerEgg == null ? '—' : bnTaka(stats.costPerEgg, decimals: 2),
              label: 'প্রতি ডিমের খরচ',
              tone: TileTone.white,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: MetricBox(
              value: () {
                final g = stats.feedPerBirdPerDayG(stats.batch.ageDays() - stats.batch.startAgeDays + 1);
                return g == null ? '—' : bnNum(g, decimals: 0);
              }(),
              unit: 'গ্রা',
              label: 'খাবার/পাখি/দিন',
              tone: TileTone.white,
            ),
          ),
        ]),
      ]),
    );
  }
}

class _LayerStageCard extends StatelessWidget {
  const _LayerStageCard({required this.batch});
  final Batch batch;

  @override
  Widget build(BuildContext context) {
    final stage = layerStage(batch.ageDays());
    const labels = {
      LayerStage.brooding: 'ব্রুডিং',
      LayerStage.growing: 'গ্রোয়িং',
      LayerStage.laying: 'লেয়িং',
    };
    return KCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          for (final s in LayerStage.values) ...[
            if (s != LayerStage.brooding) const SizedBox(width: 6),
            Expanded(
              child: Container(
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: s == stage
                      ? AppColors.green
                      : (s.index < stage.index ? AppColors.limeSoft : AppColors.greyTag),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  s == stage ? '${labels[s]} (এখন)' : labels[s]!,
                  style: AppFonts.body(
                      size: 14,
                      weight: FontWeight.w600,
                      color: s == stage ? Colors.white : AppColors.textLabel),
                ),
              ),
            ),
          ],
        ]),
        if (batch.firstEggDate != null) ...[
          const SizedBox(height: 10),
          Row(children: [
            const Icon(Icons.egg_outlined, size: 18, color: AppColors.yellowIcon),
            const SizedBox(width: 6),
            Text(
              'প্রথম ডিম: ${bnDate(batch.firstEggDate!)} '
              '(${bnDigits(batch.ageDays(batch.firstEggDate) ~/ 7)} সপ্তাহে)',
              style: AppFonts.body(size: 14),
            ),
          ]),
        ],
      ]),
    );
  }
}

class _DailyTable extends StatelessWidget {
  const _DailyTable({
    required this.logs,
    required this.showEggs,
    required this.showWeight,
    required this.hasMore,
    required this.onMore,
    required this.onTap,
  });
  final List<DailyLog> logs;
  final bool showEggs;
  final bool showWeight;
  final bool hasMore;
  final VoidCallback onMore;
  final void Function(DailyLog) onTap;

  @override
  Widget build(BuildContext context) {
    if (logs.isEmpty) {
      return const KCard(
        child: Center(child: Padding(padding: EdgeInsets.all(12), child: Text('এখনো কোনো দৈনিক এন্ট্রি নেই'))),
      );
    }
    final head = AppFonts.body(size: 14, weight: FontWeight.w600, color: AppColors.textSub);
    final cell = AppFonts.body(size: 16);
    final bold = AppFonts.number(size: 17);

    Widget cellText(String t, TextStyle s) => Expanded(child: Text(t, textAlign: TextAlign.right, style: s));

    return KCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      child: Column(children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(children: [
            Expanded(flex: 2, child: Text('তারিখ', style: head)),
            if (showEggs) cellText('ডিম', head),
            if (showEggs) cellText('ভাঙা', head),
            cellText('মৃত্যু', head),
            cellText('খাবার কেজি', head),
            if (showWeight && !showEggs) cellText('ওজন গ্রা', head),
          ]),
        ),
        for (final l in logs) ...[
          const RowDivider(),
          InkWell(
            onTap: () => onTap(l),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Row(children: [
                Expanded(
                  flex: 2,
                  child: Row(children: [
                    Text(bnDateShort(l.date), style: cell),
                    if (isSameDay(l.date, DateTime.now())) ...[
                      const SizedBox(width: 6),
                      const Tag('আজ'),
                    ],
                  ]),
                ),
                if (showEggs) cellText(bnNum(l.eggsCollected), bold),
                if (showEggs) cellText(bnNum(l.eggsBroken), cell),
                cellText(bnNum(l.deaths), cell),
                cellText(bnNum(l.feedKg), bold),
                if (showWeight && !showEggs) cellText(l.avgWeightG == null ? '—' : bnNum(l.avgWeightG), cell),
              ]),
            ),
          ),
        ],
        if (hasMore) ...[
          const RowDivider(),
          TextButton(
            onPressed: onMore,
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Text('সব রেকর্ড দেখুন', style: AppFonts.body(weight: FontWeight.w700, color: AppColors.green)),
              const Icon(Icons.chevron_right, color: AppColors.green),
            ]),
          ),
        ],
      ]),
    );
  }
}

class _LedgerList extends StatelessWidget {
  const _LedgerList({required this.entries, required this.empty});
  final List<LedgerEntry> entries;
  final String empty;

  @override
  Widget build(BuildContext context) {
    if (entries.isEmpty) {
      return KCard(
        child: Center(child: Padding(padding: const EdgeInsets.all(12), child: Text(empty))),
      );
    }
    return KCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
      child: Column(children: [
        for (var i = 0; i < entries.length; i++) ...[
          if (i > 0) const RowDivider(),
          LedgerRow(entry: entries[i]),
        ],
      ]),
    );
  }
}

/// "ভ্যাকসিন ৪ / ৭ দেওয়া হয়েছে · আসন্ন: …" (design: BatchDetail.html).
class _VaccineSummaryCard extends StatelessWidget {
  const _VaccineSummaryCard({required this.vaccines, required this.onTap});
  final List<Vaccination> vaccines;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final today = dateOnly(DateTime.now());
    final done = vaccines.where((v) => v.status == VaccineStatus.done).length;
    final active = vaccines.where((v) => v.status != VaccineStatus.skipped).length;
    final next = vaccines.where((v) => v.isPending).firstOrNull;
    final due = next != null && next.isDue(today);
    final allDone = vaccines.isNotEmpty && next == null;

    final String sub;
    if (vaccines.isEmpty) {
      sub = 'সময়সূচি নেই · যোগ করতে চাপ দিন';
    } else if (next == null) {
      sub = 'আসন্ন কোনো ভ্যাকসিন নেই';
    } else {
      final when = isSameDay(next.dueDate, today)
          ? 'আজ'
          : next.isOverdue(today)
              ? 'দেরি হয়েছে'
              : '${bnDate(next.dueDate, withYear: false)} · ${bnDigits(next.dueDate.difference(today).inDays)} দিন পরে';
      sub = 'আসন্ন: ${next.name} · $when';
    }

    return KCard(
      style: due ? CardStyle.yellow : CardStyle.tinted,
      padding: const EdgeInsets.all(12),
      onTap: onTap,
      child: Row(children: [
        const Svg('assets/svg/vial.svg', size: 48),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(
              vaccines.isEmpty
                  ? 'ভ্যাকসিন'
                  : 'ভ্যাকসিন ${bnDigits(done)} / ${bnDigits(active)} দেওয়া হয়েছে',
              style: AppFonts.heading(size: 19, color: AppColors.text),
            ),
            Text(sub, style: AppFonts.muted(size: 13)),
          ]),
        ),
        if (allDone)
          const Circ(icon: Icons.check, tone: Tone.dark, size: 40)
        else
          const Icon(Icons.chevron_right, color: AppColors.text),
      ]),
    );
  }
}

class _VaccineList extends StatelessWidget {
  const _VaccineList({required this.vaccines, required this.onTap, required this.onAll});
  final List<Vaccination> vaccines;
  final void Function(Vaccination) onTap;
  final VoidCallback onAll;

  @override
  Widget build(BuildContext context) {
    if (vaccines.isEmpty) {
      return KCard(
        child: Column(children: [
          const Text('এই ব্যাচে কোনো ভ্যাকসিন নেই'),
          TextButton(onPressed: onAll, child: const Text('ভ্যাকসিন যোগ করুন')),
        ]),
      );
    }
    final today = dateOnly(DateTime.now());
    return KCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
      child: Column(children: [
        for (var i = 0; i < vaccines.length; i++) ...[
          if (i > 0) const RowDivider(),
          InkWell(
            onTap: () => onTap(vaccines[i]),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(vaccines[i].name, style: AppFonts.body(size: 16, weight: FontWeight.w600)),
                    Text(
                      '${bnDateShort(vaccines[i].givenDate ?? vaccines[i].dueDate)} · ${bnDigits(vaccines[i].dayOfAge)} দিন বয়সে',
                      style: AppFonts.muted(size: 13),
                    ),
                  ]),
                ),
                switch (vaccines[i].status) {
                  VaccineStatus.done => const Tag('দেওয়া', icon: Icons.check),
                  VaccineStatus.skipped => const Tag('বাদ', tone: Tone.red),
                  VaccineStatus.pending => vaccines[i].isOverdue(today)
                      ? const Tag('দেরি হয়েছে', tone: Tone.red)
                      : isSameDay(vaccines[i].dueDate, today)
                          ? const Tag('আজ', tone: Tone.yellow)
                          : const Tag('বাকি', tone: Tone.grey),
                },
              ]),
            ),
          ),
        ],
        const RowDivider(),
        TextButton(
          onPressed: onAll,
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Text('ভ্যাকসিন ও ঔষধ দেখুন', style: AppFonts.body(weight: FontWeight.w700, color: AppColors.green)),
            const Icon(Icons.chevron_right, color: AppColors.green),
          ]),
        ),
      ]),
    );
  }
}
