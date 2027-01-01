import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../core/bn.dart';
import '../../core/calc.dart';
import '../../state/providers.dart';
import '../../widgets/batch_picker.dart';
import '../../widgets/ui.dart';

/// "ব্যাচ বন্ধ করবেন?" with the final results (design: CloseBatch.html).
/// Returns true when the batch was closed.
Future<bool> showCloseBatchSheet(BuildContext context, {required BatchStats stats}) async {
  final r = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: AppColors.cream,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    builder: (_) => _CloseSheet(stats: stats),
  );
  return r ?? false;
}

class _CloseSheet extends ConsumerStatefulWidget {
  const _CloseSheet({required this.stats});
  final BatchStats stats;

  @override
  ConsumerState<_CloseSheet> createState() => _CloseSheetState();
}

class _CloseSheetState extends ConsumerState<_CloseSheet> {
  DateTime _date = dateOnly(DateTime.now());
  bool _saving = false;

  Future<void> _close() async {
    setState(() => _saving = true);
    await ref.read(batchRepoProvider).close(widget.stats.batch, _date);
    if (mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.stats;
    final b = s.batch;
    final loss = s.profit < 0;
    final eggs = b.birdType.eggs && s.eggsCollected > 0;

    final tiles = <Widget>[
      _Tile(value: bnNum(s.birdsSold), label: 'বিক্রি', tone: TileTone.white),
      _Tile(value: bnPercent(s.mortalityPct, decimals: 2), label: 'মৃত্যুহার', tone: TileTone.red, color: AppColors.red),
      if (b.birdType.fcr && s.fcr != null)
        _Tile(value: bnNum(s.fcr, decimals: 2), label: 'FCR', color: AppColors.green)
      else if (eggs)
        _Tile(value: bnNum(s.goodEggs), label: 'মোট ডিম', color: AppColors.green)
      else
        _Tile(value: bnNum(s.alive), label: 'জীবিত', color: AppColors.green),
    ];
    final rows = <(String, String)>[
      if (s.weightSoldKg > 0) ('বিক্রিত ওজন', '${bnNum(s.weightSoldKg.round())} কেজি'),
      if (s.costPerKg != null) ('প্রতি কেজি উৎপাদন খরচ', bnTaka(s.costPerKg)),
      if (eggs && s.costPerEgg != null) ('প্রতি ডিম খরচ', bnTaka(s.costPerEgg, decimals: 2)),
      ('আয় − খরচ', '${bnTaka(s.income)} − ${bnTaka(s.ownCost)}'),
    ];

    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, MediaQuery.paddingOf(context).bottom + 16),
      child: SingleChildScrollView(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          Row(children: [
            PicTile(b.birdType.asset, size: 64),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('ব্যাচ বন্ধ করবেন?', style: AppFonts.heading(size: 24)),
                Text('${b.name} · ${bnDigits(b.ageDays(_date))} দিন', style: AppFonts.muted(size: 13)),
              ]),
            ),
          ]),
          const SizedBox(height: 10),
          Text(
            '${s.alive == 0 ? 'সব পাখি বিক্রি শেষ। ' : ''}'
            'বন্ধ করলে চূড়ান্ত রিপোর্ট লক হবে, নতুন এন্ট্রি দেওয়া যাবে না। প্রয়োজনে পরে আবার খোলা যাবে।',
            style: AppFonts.body(size: 14),
          ),
          if (s.alive > 0) ...[
            const SizedBox(height: 8),
            KCard(
              style: CardStyle.yellow,
              padding: const EdgeInsets.all(10),
              child: Row(children: [
                const Icon(Icons.warning_amber_rounded, color: AppColors.yellowIcon),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'হিসাবে এখনো ${bnDigits(s.alive)}টি পাখি আছে। বিক্রি বা মৃত্যু লেখা বাকি থাকলে আগে লিখে নিন।',
                    style: AppFonts.body(size: 13),
                  ),
                ),
              ]),
            ),
          ],
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(color: AppColors.section, borderRadius: BorderRadius.circular(12)),
            child: Row(children: [
              const Icon(Icons.bar_chart, color: AppColors.green),
              const SizedBox(width: 8),
              Expanded(child: Text('চূড়ান্ত ফলাফল', style: AppFonts.heading(size: 19))),
            ]),
          ),
          const SizedBox(height: 10),
          Row(children: [
            for (var i = 0; i < tiles.length; i++) ...[
              if (i > 0) const SizedBox(width: 8),
              Expanded(child: tiles[i]),
            ],
          ]),
          const SizedBox(height: 10),
          KCard(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
            child: Column(children: [
              for (var i = 0; i < rows.length; i++) ...[
                if (i > 0) const RowDivider(),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 11),
                  child: Row(children: [
                    Expanded(child: Text(rows[i].$1, style: AppFonts.body(size: 14))),
                    Text(rows[i].$2, style: AppFonts.body(size: 14, weight: FontWeight.w800)),
                  ]),
                ),
              ],
            ]),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: loss ? AppColors.red : AppColors.green,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Row(children: [
              const Svg('assets/svg/moneybag.svg', size: 36),
              const SizedBox(width: 12),
              Expanded(
                child: Text(loss ? 'নিট লোকসান' : 'নিট লাভ',
                    style: AppFonts.heading(size: 20, color: Colors.white)),
              ),
              Text(bnTaka(s.profit, signed: true),
                  style: AppFonts.number(size: 30, color: loss ? Colors.white : AppColors.limeSoft)),
            ]),
          ),
          const SizedBox(height: 10),
          FormRow(
            icon: Icons.calendar_today_outlined,
            label: 'বন্ধের তারিখ',
            last: true,
            child: PickerBox(
              text: isSameDay(_date, DateTime.now()) ? 'আজ, ${bnDateShort(_date)}' : bnDate(_date),
              onTap: () async {
                final d = await pickPastDate(context, _date, first: b.startDate);
                if (d != null) setState(() => _date = dateOnly(d));
              },
            ),
          ),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
              flex: 2,
              child: KButton(label: 'বাতিল', style: BtnStyle.outline, onPressed: () => Navigator.pop(context, false)),
            ),
            const SizedBox(width: 10),
            Expanded(
              flex: 3,
              child: KButton(label: 'হ্যাঁ, বন্ধ করুন', icon: Icons.lock_outline, onPressed: _saving ? null : _close),
            ),
          ]),
        ]),
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({required this.value, required this.label, this.tone = TileTone.green, this.color});
  final String value;
  final String label;
  final TileTone tone;
  final Color? color;

  @override
  Widget build(BuildContext context) =>
      StatTile(label: label, value: value, tone: tone, valueColor: color, valueSize: 22);
}
