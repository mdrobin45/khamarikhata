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
import 'egg_stock_screen.dart';
import 'stock_adjust_sheet.dart';

/// Days of feed left below which a type is shown in red.
const lowFeedDays = 5;

/// "খাবারের স্টক" (design: FeedStock.html).
class FeedStockScreen extends ConsumerStatefulWidget {
  const FeedStockScreen({super.key});

  @override
  ConsumerState<FeedStockScreen> createState() => _FeedStockScreenState();
}

class _FeedStockScreenState extends ConsumerState<FeedStockScreen> {
  int _shown = 15;

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(feedStockSummaryProvider).valueOrNull;
    final bagKg = ref.watch(sessionProvider).bagKg;
    final batches = ref.watch(batchesProvider).valueOrNull ?? const <Batch>[];
    final names = {for (final b in batches) b.id: b.name};
    String bags(double kg) => bnNum(kg / bagKg, decimals: (kg / bagKg).abs() < 10 ? 1 : 0);

    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppColors.cream,
        foregroundColor: AppColors.green,
        centerTitle: true,
        toolbarHeight: 64,
        title: Text('খাবারের স্টক', style: AppFonts.heading(size: 28, weight: FontWeight.w800)),
      ),
      body: s == null
          ? const Center(child: CircularProgressIndicator(color: AppColors.green))
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
              children: [
                KCard(
                  style: CardStyle.tinted,
                  child: Row(children: [
                    Container(
                      width: 80,
                      height: 80,
                      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
                      alignment: Alignment.center,
                      child: const Svg('assets/svg/sack.svg', size: 60),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('স্টকে আছে', style: AppFonts.body(size: 14)),
                        Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
                          Flexible(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text('~${bags(s.stockKg)}',
                                  style: AppFonts.number(size: 32, color: s.stockKg < 0 ? AppColors.red : AppColors.green)),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text('বস্তা', style: AppFonts.body(weight: FontWeight.w700, color: AppColors.green)),
                        ]),
                        Text(
                          '${bnNum(s.stockKg.round())} কেজি'
                          '${s.avgDailyKg > 0 ? ' · দৈনিক ${bnNum(s.avgDailyKg.round())} কেজি খরচে' : ''}',
                          style: AppFonts.muted(size: 13),
                        ),
                        if (s.daysLeft != null) ...[
                          const SizedBox(height: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            decoration: BoxDecoration(
                              color: s.daysLeft! < lowFeedDays ? AppColors.red : AppColors.green,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Row(mainAxisSize: MainAxisSize.min, children: [
                              const Icon(Icons.schedule, size: 18, color: Colors.white),
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  s.daysLeft! <= 0 ? 'স্টক শেষ' : '~${bnDigits(s.daysLeft!.floor())} দিন চলবে',
                                  style: AppFonts.body(size: 13, weight: FontWeight.w700, color: Colors.white),
                                ),
                              ),
                            ]),
                          ),
                        ],
                      ]),
                    ),
                  ]),
                ),
                if (s.types.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Text('ধরন অনুযায়ী', style: AppFonts.heading(size: 22, weight: FontWeight.w800)),
                  const SizedBox(height: 8),
                  KCard(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                    child: Column(children: [
                      for (var i = 0; i < s.types.length; i++) ...[
                        if (i > 0) const RowDivider(),
                        _TypeRow(stock: s.types[i], bags: bags, names: names),
                      ],
                    ]),
                  ),
                ],
                const SizedBox(height: 16),
                Text('সাম্প্রতিক', style: AppFonts.heading(size: 22, weight: FontWeight.w800)),
                const SizedBox(height: 8),
                if (s.lines.isEmpty)
                  const KCard(child: Center(child: Text('এখনো কোনো খাবারের হিসাব নেই')))
                else
                  KCard(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
                    child: Column(children: [
                      for (var i = 0; i < s.lines.length && i < _shown; i++) ...[
                        if (i > 0) const RowDivider(),
                        StockLineRow(line: s.lines[i], batchName: names[s.lines[i].batchId], unit: ''),
                      ],
                      if (s.lines.length > _shown) ...[
                        const RowDivider(),
                        TextButton(onPressed: () => setState(() => _shown += 30), child: const Text('আরও দেখুন')),
                      ],
                    ]),
                  ),
                const SizedBox(height: 8),
                Text(
                  'সংখ্যাগুলো কেজিতে · প্রতি বস্তা ${bnNum(bagKg)} কেজি (সেটিংসে বদলানো যায়)',
                  style: AppFonts.muted(size: 13),
                ),
              ],
            ),
      bottomNavigationBar: FootBar(children: [
        Expanded(
          flex: 3,
          child: KButton(
            label: 'খাবার কেনা',
            icon: Icons.shopping_cart_outlined,
            onPressed: () => context.push(Routes.expense(category: ExpenseCategory.feed)),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          flex: 2,
          child: KButton(
            label: 'সমন্বয়',
            style: BtnStyle.outline,
            onPressed: () => showStockAdjustSheet(context, kind: StockKind.feed, currentStock: s?.stockKg ?? 0),
          ),
        ),
      ]),
    );
  }
}

class _TypeRow extends StatelessWidget {
  const _TypeRow({required this.stock, required this.bags, required this.names});
  final FeedTypeStock stock;
  final String Function(double kg) bags;
  final Map<String, String> names;

  @override
  Widget build(BuildContext context) {
    final t = stock;
    final days = t.daysLeft;
    final low = days != null && days < lowFeedDays;
    final wholeDays = days == null ? 0 : (days < 0 ? 0 : days.floor());
    // Full bar = two weeks of feed.
    final frac = days == null ? (t.stockKg > 0 ? 1.0 : 0.0) : (days / 14).clamp(0, 1).toDouble();
    final batchNames = [for (final id in t.recentBatchIds) if (names[id] != null) names[id]!];

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Flexible(
            child: Text(t.type ?? 'ধরন লেখা নেই', style: AppFonts.body(size: 16, weight: FontWeight.w700)),
          ),
          if (t.company) ...[
            const SizedBox(width: 6),
            const Tag('কোম্পানির', tone: Tone.blue),
          ],
          const Spacer(),
          if (low)
            Tag('কম: ~${bnDigits(wholeDays)} দিন', tone: Tone.red)
          else
            Text(
              '${bags(t.stockKg)} বস্তা${days == null ? '' : ' · ~${bnDigits(wholeDays)} দিন'}',
              style: AppFonts.body(size: 14),
            ),
        ]),
        const SizedBox(height: 8),
        ProgressBar5(frac, color: low ? AppColors.red : AppColors.greenBright),
        if (low || batchNames.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(
            [
              '${bags(t.stockKg)} বস্তা (${bnNum(t.stockKg.round())} কেজি)',
              if (batchNames.isNotEmpty) batchNames.join(', '),
            ].join(' · '),
            style: AppFonts.muted(size: 13),
          ),
        ],
      ]),
    );
  }
}
