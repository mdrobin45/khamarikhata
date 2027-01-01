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
import 'stock_adjust_sheet.dart';

/// "ডিমের স্টক" (design: EggStock.html).
class EggStockScreen extends ConsumerStatefulWidget {
  const EggStockScreen({super.key});

  @override
  ConsumerState<EggStockScreen> createState() => _EggStockScreenState();
}

class _EggStockScreenState extends ConsumerState<EggStockScreen> {
  String? _batchId;
  int _shown = 15;

  @override
  Widget build(BuildContext context) {
    final batches = ref.watch(batchesProvider).valueOrNull ?? const <Batch>[];
    final eggBatches = batches.where((b) => b.birdType.eggs).toList();
    final names = {for (final b in batches) b.id: b.name};
    final s = ref.watch(eggStockSummaryProvider(_batchId)).valueOrNull;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppColors.cream,
        foregroundColor: AppColors.green,
        centerTitle: true,
        toolbarHeight: 64,
        title: Text('ডিমের স্টক', style: AppFonts.heading(size: 28, weight: FontWeight.w800)),
      ),
      body: s == null
          ? const Center(child: CircularProgressIndicator(color: AppColors.green))
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
              children: [
                if (eggBatches.length > 1) ...[
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(children: [
                      Pill('সব ব্যাচ', selected: _batchId == null, onTap: () => setState(() => _batchId = null)),
                      for (final b in eggBatches) ...[
                        const SizedBox(width: 8),
                        Pill(b.name, selected: _batchId == b.id, onTap: () => setState(() => _batchId = b.id)),
                      ],
                    ]),
                  ),
                  const SizedBox(height: 12),
                ],
                KCard(
                  style: CardStyle.yellow,
                  child: Row(children: [
                    Container(
                      width: 80,
                      height: 80,
                      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
                      alignment: Alignment.center,
                      child: const Svg('assets/svg/eggs.svg', size: 62),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('এখন স্টকে আছে', style: AppFonts.body(size: 14)),
                        Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
                          Flexible(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text(bnNum(s.stock),
                                  style: AppFonts.number(size: 34, color: s.stock < 0 ? AppColors.red : AppColors.text)),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text('পিস', style: AppFonts.body(weight: FontWeight.w700)),
                        ]),
                        const SizedBox(height: 6),
                        Wrap(spacing: 8, runSpacing: 6, children: [
                          _WhiteChip('${bnNum(s.trays)} ট্রে'),
                          _WhiteChip('${bnNum(s.hali)} হালি'),
                        ]),
                      ]),
                    ),
                  ]),
                ),
                if (s.stock < 0) ...[
                  const SizedBox(height: 8),
                  Text('স্টক মাইনাস দেখাচ্ছে: কোনো সংগ্রহ লেখা বাকি থাকতে পারে, অথবা "সমন্বয়" দিয়ে গুনে মিলিয়ে নিন।',
                      style: AppFonts.body(size: 13, color: AppColors.red)),
                ],
                const SizedBox(height: 12),
                KCard(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    const SizedBox(height: 6),
                    const SectionHeader('স্টক কীভাবে হিসাব হলো', icon: Icons.bar_chart),
                    _Line('মোট সংগ্রহ', s.collected, positive: true),
                    _Line('ভাঙা / নষ্ট', -s.broken),
                    _Line('বিক্রি', -s.sold),
                    _Line('নিজের ব্যবহার', -s.ownUse),
                    _Line('হ্যাচারিতে পাঠানো', -s.toHatchery),
                    if (s.adjusted != 0) _Line('সমন্বয়', s.adjusted, positive: s.adjusted > 0),
                    Container(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      decoration: const BoxDecoration(
                        border: Border(top: BorderSide(color: AppColors.inputBorder, style: BorderStyle.solid)),
                      ),
                      child: Row(children: [
                        Expanded(child: Text('বর্তমান স্টক', style: AppFonts.heading(size: 19))),
                        Text('${bnNum(s.stock)} পিস', style: AppFonts.number(size: 24, color: AppColors.green)),
                      ]),
                    ),
                  ]),
                ),
                const SizedBox(height: 16),
                Text('সাম্প্রতিক', style: AppFonts.heading(size: 22, weight: FontWeight.w800)),
                const SizedBox(height: 8),
                if (s.lines.isEmpty)
                  const KCard(child: Center(child: Text('এখনো কোনো ডিমের হিসাব নেই')))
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
              ],
            ),
      bottomNavigationBar: FootBar(children: [
        Expanded(
          flex: 3,
          child: KButton(
            label: 'ডিম বিক্রি',
            icon: Icons.payments_outlined,
            onPressed: () => context.push(Routes.income(batchId: _batchId, category: IncomeCategory.eggs)),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          flex: 2,
          child: KButton(
            label: 'সমন্বয়',
            style: BtnStyle.outline,
            onPressed: () => showStockAdjustSheet(context,
                kind: StockKind.egg, batchId: _batchId, currentStock: (s?.stock ?? 0).toDouble()),
          ),
        ),
      ]),
    );
  }
}

class _WhiteChip extends StatelessWidget {
  const _WhiteChip(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
        child: Text(text, style: AppFonts.body(size: 14, weight: FontWeight.w700)),
      );
}

class _Line extends StatelessWidget {
  const _Line(this.label, this.value, {this.positive = false});
  final String label;
  final int value;
  final bool positive;

  @override
  Widget build(BuildContext context) {
    final color = value == 0 ? AppColors.text : (positive ? AppColors.green : AppColors.red);
    final text = value == 0 ? '০' : (value < 0 ? '−${bnNum(-value)}' : bnNum(value));
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 11),
      decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: AppColors.divider))),
      child: Row(children: [
        Expanded(child: Text(label, style: AppFonts.body())),
        Text(text, style: AppFonts.number(size: 18, color: color)),
      ]),
    );
  }
}

/// One movement row, shared by the egg and feed stock pages.
class StockLineRow extends ConsumerWidget {
  const StockLineRow({super.key, required this.line, this.batchName, required this.unit});
  final StockLine line;
  final String? batchName;

  /// Suffix after the number ('' for eggs).
  final String unit;

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: AppColors.cream,
        title: Text('এই সমন্বয় মুছবেন?', style: AppFonts.heading(size: 22)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('না')),
          TextButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('মুছুন', style: TextStyle(color: AppColors.red))),
        ],
      ),
    );
    if (ok == true) await ref.read(stockRepoProvider).delete(line.moveId!);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = line;
    final (IconData icon, Tone tone, String title) = switch (l.type) {
      StockLineType.collect => (Icons.arrow_upward, Tone.green, 'সংগ্রহ (ভালো ডিম)'),
      StockLineType.sale => (Icons.arrow_downward, Tone.red, 'বিক্রি'),
      StockLineType.ownUse => (Icons.home_outlined, Tone.grey, 'নিজের ব্যবহার'),
      StockLineType.damaged => (Icons.broken_image_outlined, Tone.red, 'ভাঙা / নষ্ট'),
      StockLineType.hatchery => (Icons.egg_alt_outlined, Tone.yellow, 'হ্যাচারিতে পাঠানো'),
      StockLineType.adjust => (Icons.tune, Tone.blue, 'সমন্বয়'),
      StockLineType.purchase => (Icons.shopping_cart_outlined, Tone.green, 'কেনা'),
      StockLineType.company => (Icons.local_shipping_outlined, Tone.blue, 'কোম্পানি থেকে'),
      StockLineType.feeding => (Icons.arrow_downward, Tone.red, 'খাওয়ানো'),
    };
    final sub = [
      bnRelativeDay(l.date),
      if (l.batchCount > 0) '${bnDigits(l.batchCount)}টি ব্যাচ' else if (batchName != null) batchName!,
      if (l.detail != null && l.detail!.isNotEmpty) l.detail!,
    ].join(' · ');
    final qtyText = '${l.qty > 0 ? '+' : (l.qty < 0 ? '−' : '')}${bnNum(l.qty.abs().round())}$unit';

    return InkWell(
      onLongPress: l.moveId == null ? null : () => _delete(context, ref),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(children: [
          Sq(icon: icon, tone: tone),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(l.title ?? title, style: AppFonts.body(size: 16, weight: FontWeight.w700)),
              Text(sub, style: AppFonts.muted(size: 13)),
            ]),
          ),
          Text(qtyText,
              style: AppFonts.number(
                  size: 18, color: l.qty < 0 ? AppColors.red : (l.qty > 0 ? AppColors.green : AppColors.text))),
        ]),
      ),
    );
  }
}
