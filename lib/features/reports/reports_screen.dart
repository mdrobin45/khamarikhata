import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/bn.dart';
import '../../core/calc.dart';
import '../../core/reports.dart';
import '../../data/models/models.dart';
import '../../state/providers.dart';
import '../../widgets/charts.dart';
import '../../widgets/ui.dart';

/// "রিপোর্ট" (design: Reports.html).
class ReportsScreen extends ConsumerStatefulWidget {
  const ReportsScreen({super.key});

  @override
  ConsumerState<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends ConsumerState<ReportsScreen> {
  bool _byBatch = false;
  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);

  String _summaryText(MonthFigures m, String? farmName) {
    final b = StringBuffer()
      ..writeln('${farmName ?? 'খামারি খাতা'} · ${bnMonths[m.month - 1]} ${bnDigits(m.year)}')
      ..writeln('মোট আয়: ${bnTaka(m.income)}')
      ..writeln('মোট খরচ: ${bnTaka(m.expense)}')
      ..writeln('${m.profit < 0 ? 'লোকসান' : 'লাভ'}: ${bnTaka(m.profit.abs())}');
    if (m.expenseGroups.isNotEmpty) {
      b.writeln('\nখরচ:');
      for (final e in m.expenseGroups) {
        b.writeln('• ${e.key.label}: ${bnTaka(e.value)}');
      }
    }
    if (m.incomeGroups.isNotEmpty) {
      b.writeln('\nআয়:');
      for (final e in m.incomeGroups) {
        b.writeln('• ${e.key.label}: ${bnTaka(e.value)}');
      }
    }
    return b.toString();
  }

  @override
  Widget build(BuildContext context) {
    final expenses = ref.watch(allExpensesProvider).valueOrNull ?? const <Expense>[];
    final incomes = ref.watch(allIncomesProvider).valueOrNull ?? const <Income>[];
    final farmName = ref.watch(farmProvider).valueOrNull?.name;
    final months = monthlyFigures(expenses: expenses, incomes: incomes, lastMonth: _month);
    final current = months.last;
    final now = DateTime.now();
    final canNext = _month.isBefore(DateTime(now.year, now.month));
    final first = firstRecordMonth(expenses, incomes);
    final canPrev = first == null || _month.isAfter(first);

    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppColors.cream,
        foregroundColor: AppColors.green,
        centerTitle: true,
        toolbarHeight: 64,
        title: Text('রিপোর্ট', style: AppFonts.heading(size: 28, weight: FontWeight.w800)),
        actions: [
          if (!_byBatch)
            IconButton(
              tooltip: 'সারাংশ কপি করুন',
              icon: const Icon(Icons.copy_all_outlined),
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: _summaryText(current, farmName)));
                if (context.mounted) showToast(context, 'সারাংশ কপি হয়েছে, মেসেজে পেস্ট করে পাঠাতে পারেন');
              },
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        children: [
          Segmented<bool>(
            options: const [false, true],
            labelOf: (b) => b ? 'ব্যাচভিত্তিক' : 'মাসিক',
            selected: _byBatch,
            onChanged: (b) => setState(() => _byBatch = b),
          ),
          const SizedBox(height: 12),
          if (_byBatch) const _BatchReport() else ..._monthly(months, current, canPrev, canNext),
        ],
      ),
    );
  }

  List<Widget> _monthly(List<MonthFigures> months, MonthFigures m, bool canPrev, bool canNext) {
    final labels = [for (final f in months) bnMonthsShort[f.month - 1]];
    final lossMonths = [for (final f in months) if (f.profit < 0 && (f.income > 0 || f.expense > 0)) bnMonths[f.month - 1]];
    final hasAny = months.any((f) => f.income > 0 || f.expense > 0);

    return [
      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        _RoundBtn(icon: Icons.chevron_left, onTap: canPrev ? () => setState(() => _month = DateTime(_month.year, _month.month - 1)) : null),
        const SizedBox(width: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
          decoration: BoxDecoration(color: AppColors.greenLight, borderRadius: BorderRadius.circular(24)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.calendar_today_outlined, size: 18, color: AppColors.green),
            const SizedBox(width: 8),
            Text('${bnMonths[m.month - 1]} ${bnDigits(m.year)}', style: AppFonts.heading(size: 18)),
          ]),
        ),
        const SizedBox(width: 8),
        _RoundBtn(icon: Icons.chevron_right, onTap: canNext ? () => setState(() => _month = DateTime(_month.year, _month.month + 1)) : null),
      ]),
      const SizedBox(height: 12),
      Row(children: [
        Expanded(
          child: StatTile(
            label: 'মোট আয়',
            value: bnTaka(m.income),
            asset: 'assets/svg/coins-g.svg',
            valueColor: AppColors.green,
            valueSize: 24,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: StatTile(
            label: 'মোট খরচ',
            value: bnTaka(m.expense),
            asset: 'assets/svg/coins-r.svg',
            tone: TileTone.red,
            valueColor: AppColors.redDark,
            valueSize: 24,
          ),
        ),
      ]),
      const SizedBox(height: 10),
      Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: m.profit < 0 ? AppColors.red : AppColors.green,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Row(children: [
          const Svg('assets/svg/chartup.svg', size: 44),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(m.profit < 0 ? 'এই মাসের লোকসান' : 'এই মাসের লাভ',
                  style: AppFonts.body(size: 14, color: const Color(0xFFD7EBC8))),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(bnTaka(m.profit, signed: true), style: AppFonts.number(size: 32, color: Colors.white)),
              ),
            ]),
          ),
        ]),
      ),
      if (!hasAny) ...[
        const SizedBox(height: 16),
        const EmptyState(
          asset: 'assets/svg/chartup.svg',
          title: 'এই সময়ে কোনো হিসাব নেই',
          message: 'আয়-খরচ লিখলে এখানে চার্ট দেখা যাবে',
        ),
      ] else ...[
        const SizedBox(height: 12),
        KCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _ChartTitle('আয় বনাম খরচ'),
            const SizedBox(height: 6),
            Row(children: [
              const _Legend(color: AppColors.green, label: 'আয়'),
              const SizedBox(width: 14),
              const _Legend(color: AppColors.red, label: 'খরচ'),
            ]),
            const SizedBox(height: 10),
            IncomeExpenseBars(
              labels: labels,
              income: [for (final f in months) f.income],
              expense: [for (final f in months) f.expense],
              highlight: months.length - 1,
            ),
          ]),
        ),
        const SizedBox(height: 12),
        KCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _ChartTitle('মাসিক লাভ'),
            const SizedBox(height: 10),
            ProfitLine(labels: labels, values: [for (final f in months) f.profit]),
            const SizedBox(height: 6),
            Text(
              lossMonths.isEmpty
                  ? 'এই ${bnDigits(months.length)} মাসে কোনো মাসে লোকসান হয়নি'
                  : lossMonths.length == 1
                      ? 'শুধু ${lossMonths.first} মাসে খরচ আয়ের চেয়ে বেশি ছিল'
                      : '${lossMonths.join(', ')} মাসে খরচ আয়ের চেয়ে বেশি ছিল',
              style: AppFonts.muted(size: 13),
            ),
          ]),
        ),
      ],
      if (m.expenseGroups.isNotEmpty) ...[
        const SizedBox(height: 12),
        KCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('খরচ কোথায় গেল', style: AppFonts.heading(size: 21)),
            const SizedBox(height: 8),
            for (final e in m.expenseGroups)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 7),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Row(children: [
                    Expanded(
                      child: Text.rich(TextSpan(children: [
                        TextSpan(text: e.key.label, style: AppFonts.body(size: 15)),
                        TextSpan(
                            text: ' (${bnPercent(m.expense == 0 ? 0 : e.value * 100 / m.expense, decimals: 0)})',
                            style: AppFonts.muted(size: 13)),
                      ])),
                    ),
                    Text(bnTaka(e.value), style: AppFonts.body(weight: FontWeight.w800)),
                  ]),
                  const SizedBox(height: 6),
                  ShareBar(m.expense == 0 ? 0 : e.value / m.expense),
                ]),
              ),
          ]),
        ),
      ],
      if (m.incomeGroups.isNotEmpty) ...[
        const SizedBox(height: 12),
        KCard(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Padding(
              padding: const EdgeInsets.only(top: 6, bottom: 4),
              child: Text('আয় এলো কোথা থেকে', style: AppFonts.heading(size: 21)),
            ),
            for (var i = 0; i < m.incomeGroups.length; i++) ...[
              if (i > 0) const RowDivider(),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Row(children: [
                  Svg(m.incomeGroups[i].key.asset, size: 36),
                  const SizedBox(width: 12),
                  Expanded(child: Text(m.incomeGroups[i].key.label, style: AppFonts.body(size: 15))),
                  Text(bnTaka(m.incomeGroups[i].value), style: AppFonts.body(weight: FontWeight.w800)),
                ]),
              ),
            ],
          ]),
        ),
      ],
      const SizedBox(height: 10),
      Text(
        'খরচে কোম্পানির দেওয়া খাবার-ঔষধ ও নিজের হ্যাচারির বাচ্চা ধরা হয়নি।',
        style: AppFonts.muted(size: 12),
      ),
    ];
  }
}

class _BatchReport extends ConsumerWidget {
  const _BatchReport();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stats = ref.watch(allBatchStatsProvider).valueOrNull ?? const <BatchStats>[];
    final hatches = ref.watch(allHatchStatsProvider).valueOrNull ?? const <HatchStats>[];
    if (stats.isEmpty && hatches.isEmpty) {
      return const EmptyState(asset: 'assets/svg/chick.svg', title: 'এখনো কোনো ব্যাচ নেই');
    }
    final sorted = [...stats]..sort((a, b) => b.batch.startDate.compareTo(a.batch.startDate));
    final totalProfit = stats.fold(0.0, (s, b) => s + b.profit);

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      KCard(
        style: totalProfit < 0 ? CardStyle.red : CardStyle.tinted,
        child: Row(children: [
          Expanded(
            child: Text('সব ব্যাচ মিলিয়ে ${totalProfit < 0 ? 'লোকসান' : 'লাভ'}',
                style: AppFonts.heading(size: 18, color: AppColors.text)),
          ),
          Text(bnTaka(totalProfit, signed: true),
              style: AppFonts.number(size: 24, color: totalProfit < 0 ? AppColors.red : AppColors.green)),
        ]),
      ),
      const SizedBox(height: 12),
      for (final s in sorted) ...[
        _BatchReportCard(stats: s),
        const SizedBox(height: 10),
      ],
      if (hatches.any((h) => h.hatch.isDone)) ...[
        const SizedBox(height: 6),
        Text('হ্যাচারি', style: AppFonts.heading(size: 21, weight: FontWeight.w800)),
        const SizedBox(height: 8),
        for (final h in hatches.where((h) => h.hatch.isDone)) ...[
          KCard(
            padding: const EdgeInsets.all(12),
            onTap: () => context.push(Routes.hatch(h.hatch.id)),
            child: Row(children: [
              const Svg('assets/svg/incubator.svg', size: 40),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(h.hatch.name, style: AppFonts.heading(size: 18)),
                  Text(
                    'ফোটার হার ${bnPercent(h.hatch.hatchPct)} · খরচ ${bnTaka(h.totalCost)} · বিক্রি ${bnTaka(h.income)}',
                    style: AppFonts.muted(size: 13),
                  ),
                ]),
              ),
              const Icon(Icons.chevron_right),
            ]),
          ),
          const SizedBox(height: 10),
        ],
      ],
    ]);
  }
}

class _BatchReportCard extends StatelessWidget {
  const _BatchReportCard({required this.stats});
  final BatchStats stats;

  @override
  Widget build(BuildContext context) {
    final s = stats;
    final b = s.batch;
    final loss = s.profit < 0;
    final metrics = <(String, String)>[
      ('আয়', bnTaka(s.income)),
      ('নিজের খরচ', bnTaka(s.ownCost)),
      ('মৃত্যুহার', bnPercent(s.mortalityPct)),
      if (b.birdType.fcr && s.fcr != null) ('FCR', bnNum(s.fcr, decimals: 2)),
      if (b.birdType.eggs && s.costPerEgg != null) ('প্রতি ডিম খরচ', bnTaka(s.costPerEgg, decimals: 2)),
      if (s.costPerKg != null) ('প্রতি কেজি খরচ', bnTaka(s.costPerKg, decimals: 1)),
    ];
    return KCard(
      padding: const EdgeInsets.all(14),
      onTap: () => context.push(Routes.batch(b.id)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          PicTile(b.birdType.asset, size: 48),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(b.name, style: AppFonts.heading(size: 19)),
              Text(
                '${b.isActive ? 'চলমান' : 'শেষ'} · ${bnDateShort(b.startDate)}${b.closedAt != null ? ' – ${bnDateShort(b.closedAt!)}' : ''}${b.isContract ? ' · চুক্তি' : ''}',
                style: AppFonts.muted(size: 13),
              ),
            ]),
          ),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text(loss ? 'লোকসান' : 'লাভ', style: AppFonts.muted(size: 12)),
            Text(bnTaka(s.profit.abs()),
                style: AppFonts.number(size: 20, color: loss ? AppColors.red : AppColors.green)),
          ]),
        ]),
        const SizedBox(height: 10),
        Wrap(spacing: 8, runSpacing: 6, children: [
          for (final (label, value) in metrics) Tag('$label $value', tone: Tone.grey),
        ]),
      ]),
    );
  }
}

class _RoundBtn extends StatelessWidget {
  const _RoundBtn({required this.icon, this.onTap});
  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Material(
        color: AppColors.greenLight.withValues(alpha: onTap == null ? 0.4 : 1),
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Icon(icon, color: onTap == null ? AppColors.textMuted : AppColors.green),
          ),
        ),
      );
}

class _ChartTitle extends StatelessWidget {
  const _ChartTitle(this.title);
  final String title;

  @override
  Widget build(BuildContext context) => Row(children: [
        Expanded(child: Text(title, style: AppFonts.heading(size: 21))),
        Text('হাজার টাকায়', style: AppFonts.muted(size: 12)),
      ]);
}

class _Legend extends StatelessWidget {
  const _Legend({required this.color, required this.label});
  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        Container(width: 12, height: 12, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3))),
        const SizedBox(width: 6),
        Text(label, style: AppFonts.body(size: 13)),
      ]);
}
