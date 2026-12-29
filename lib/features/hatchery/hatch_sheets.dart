import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../core/bn.dart';
import '../../core/calc.dart';
import '../../core/domain.dart';
import '../../data/models/models.dart';
import '../../state/providers.dart';
import '../../widgets/batch_picker.dart';
import '../../widgets/ui.dart';

/// Records (or corrects) one hatch step: candling 1, candling 2 or hatch day.
Future<void> showHatchStepSheet(BuildContext context, {required HatchBatch hatch, required HatchStep step}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: AppColors.cream,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    builder: (_) => _StepSheet(hatch: hatch, step: step),
  );
}

class _StepSheet extends ConsumerStatefulWidget {
  const _StepSheet({required this.hatch, required this.step});
  final HatchBatch hatch;
  final HatchStep step;

  @override
  ConsumerState<_StepSheet> createState() => _StepSheetState();
}

class _StepSheetState extends ConsumerState<_StepSheet> {
  final _a = TextEditingController();
  final _b = TextEditingController();
  late DateTime _date;
  bool _saving = false;

  HatchBatch get h => widget.hatch;

  @override
  void initState() {
    super.initState();
    final today = dateOnly(DateTime.now());
    switch (widget.step) {
      case HatchStep.candle1:
        _date = h.candle1Date ?? _notAfter(h.candle1Due, today);
        if (h.infertile != null) _a.text = '${h.infertile}';
      case HatchStep.candle2:
        _date = h.candle2Date ?? _notAfter(h.candle2Due, today);
        if (h.deadEmbryo != null) _a.text = '${h.deadEmbryo}';
      case HatchStep.hatch:
      case HatchStep.done:
        _date = h.hatchDate ?? _notAfter(h.expectedHatch, today);
        if (h.hatched != null) _a.text = '${h.hatched}';
        if (h.weak != null) _b.text = '${h.weak}';
    }
  }

  static DateTime _notAfter(DateTime d, DateTime today) => d.isAfter(today) ? today : d;

  @override
  void dispose() {
    _a.dispose();
    _b.dispose();
    super.dispose();
  }

  /// Eggs going into this step.
  int get _input => switch (widget.step) {
        HatchStep.candle1 => h.eggCount,
        HatchStep.candle2 => h.fertile ?? h.eggCount,
        _ => h.aliveEmbryos ?? h.fertile ?? h.eggCount,
      };

  Future<void> _save() async {
    final a = parseBnInt(_a.text);
    final b = parseBnInt(_b.text) ?? 0;
    if (a == null) return showToast(context, 'সংখ্যা লিখুন');
    if (a > _input) return showToast(context, '${bnDigits(_input)}টির বেশি হতে পারে না');
    if (widget.step == HatchStep.hatch || widget.step == HatchStep.done) {
      if (b > a) return showToast(context, 'দুর্বল বাচ্চা ফোটা বাচ্চার চেয়ে বেশি হতে পারে না');
    }
    setState(() => _saving = true);
    final updated = switch (widget.step) {
      HatchStep.candle1 => h.withStep(candle1Date: _date, infertile: a),
      HatchStep.candle2 => h.withStep(candle2Date: _date, deadEmbryo: a),
      _ => h.withStep(hatchDate: _date, hatched: a, weak: b),
    };
    await ref.read(hatchRepoProvider).update(updated);
    if (!mounted) return;
    Navigator.pop(context);
    showToast(context, '${hatchStepLabel(widget.step == HatchStep.done ? HatchStep.hatch : widget.step)} সেভ হয়েছে');
  }

  @override
  Widget build(BuildContext context) {
    final isHatch = widget.step == HatchStep.hatch || widget.step == HatchStep.done;
    final (String title, String labelA, String helpA) = switch (widget.step) {
      HatchStep.candle1 => (
          'ক্যান্ডলিং-১',
          'অনিষিক্ত (বাতিল) ডিম',
          'আলোয় ধরলে যে ডিমে রক্তনালী দেখা যায় না, সেগুলো বাদ দিন'
        ),
      HatchStep.candle2 => (
          'ক্যান্ডলিং-২',
          'মৃত ভ্রূণ',
          'যে ডিমে ভ্রূণ নড়ছে না বা অন্ধকার দাগ, সেগুলো বাদ দিন'
        ),
      _ => ('ফোটা', 'ফোটা বাচ্চা', 'সুস্থ ও দুর্বল মিলিয়ে মোট কতটি ফুটেছে'),
    };
    final a = parseBnInt(_a.text);
    final String? result = a == null || a > _input
        ? null
        : switch (widget.step) {
            HatchStep.candle1 => 'নিষিক্ত ${bnDigits(_input - a)}টি (${bnPercent((_input - a) * 100 / _input)})',
            HatchStep.candle2 => 'জীবিত ভ্রূণ ${bnDigits(_input - a)}টি',
            _ => 'ফোটার হার ${bnPercent(h.eggCount == 0 ? 0 : a * 100 / h.eggCount)}',
          };

    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, MediaQuery.viewInsetsOf(context).bottom + 16),
      child: SingleChildScrollView(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          Text('$title · ${h.name}', style: AppFonts.heading(size: 24)),
          Text('মেশিনে ছিল ${bnDigits(_input)}টি ডিম', style: AppFonts.muted(size: 14)),
          const SizedBox(height: 12),
          Field(
            label: 'তারিখ',
            child: PickerBox(
              text: bnDate(_date),
              onTap: () async {
                final d = await pickPastDate(context, _date, first: h.setDate);
                if (d != null) setState(() => _date = dateOnly(d));
              },
            ),
          ),
          const SizedBox(height: 12),
          Field(
            label: labelA,
            helper: helpA,
            required: true,
            child: KInput(
              controller: _a,
              number: true,
              decimal: false,
              suffix: 'টি',
              autofocus: true,
              onChanged: (_) => setState(() {}),
            ),
          ),
          if (isHatch) ...[
            const SizedBox(height: 12),
            Field(
              label: 'এর মধ্যে দুর্বল / বিকলাঙ্গ',
              child: KInput(controller: _b, number: true, decimal: false, suffix: 'টি'),
            ),
          ],
          if (result != null) ...[
            const SizedBox(height: 12),
            KCard(style: CardStyle.tinted, padding: const EdgeInsets.all(12), child: Text(result, style: AppFonts.body(weight: FontWeight.w700))),
          ],
          const SizedBox(height: 16),
          KButton(label: 'সেভ করুন', icon: Icons.check, onPressed: _saving ? null : _save),
        ]),
      ),
    );
  }
}

/// Sells hatched chicks.
Future<void> showSellChicksDialog(BuildContext context, {required HatchStats stats}) {
  return showDialog<void>(context: context, builder: (_) => _SellChicksDialog(stats: stats));
}

class _SellChicksDialog extends ConsumerStatefulWidget {
  const _SellChicksDialog({required this.stats});
  final HatchStats stats;

  @override
  ConsumerState<_SellChicksDialog> createState() => _SellChicksDialogState();
}

class _SellChicksDialogState extends ConsumerState<_SellChicksDialog> {
  late final _count = TextEditingController(text: '${widget.stats.remaining}');
  final _rate = TextEditingController();
  final _buyer = TextEditingController();
  DateTime _date = dateOnly(DateTime.now());
  PaymentMethod _payment = PaymentMethod.cash;

  @override
  void dispose() {
    _count.dispose();
    _rate.dispose();
    _buyer.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final n = parseBnInt(_count.text) ?? 0;
    final rate = parseBnNum(_rate.text) ?? 0;
    if (n <= 0) return showToast(context, 'বাচ্চার সংখ্যা লিখুন');
    if (n > widget.stats.remaining) {
      return showToast(context, 'হাতে আছে ${bnDigits(widget.stats.remaining)}টি');
    }
    if (rate <= 0) return showToast(context, 'প্রতিটির দাম লিখুন');
    await ref.read(hatchRepoProvider).sellChicks(widget.stats.hatch,
        count: n, rate: rate, date: _date, buyer: _buyer.text, payment: _payment);
    if (!mounted) return;
    Navigator.pop(context);
    showToast(context, 'বাচ্চা বিক্রি যোগ হয়েছে · ${bnTaka(n * rate)}');
  }

  @override
  Widget build(BuildContext context) {
    final n = parseBnInt(_count.text) ?? 0;
    final rate = parseBnNum(_rate.text) ?? 0;
    return AlertDialog(
      backgroundColor: AppColors.cream,
      title: Text('বাচ্চা বিক্রি', style: AppFonts.heading(size: 24)),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('হাতে আছে ${bnDigits(widget.stats.remaining)}টি', style: AppFonts.muted(size: 14)),
          const SizedBox(height: 10),
          Field(
            label: 'কতটি',
            child: KInput(
                controller: _count, number: true, decimal: false, suffix: 'টি', onChanged: (_) => setState(() {})),
          ),
          const SizedBox(height: 10),
          Field(
            label: 'প্রতিটির দাম',
            child: KInput(controller: _rate, number: true, prefix: '৳', onChanged: (_) => setState(() {})),
          ),
          const SizedBox(height: 10),
          Field(label: 'ক্রেতা', child: KInput(controller: _buyer)),
          const SizedBox(height: 10),
          Field(
            label: 'তারিখ',
            child: PickerBox(
              text: bnDate(_date),
              onTap: () async {
                final d = await pickPastDate(context, _date);
                if (d != null) setState(() => _date = dateOnly(d));
              },
            ),
          ),
          const SizedBox(height: 10),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final p in PaymentMethod.values)
              Pill(p.label, small: true, selected: _payment == p, onTap: () => setState(() => _payment = p)),
          ]),
          if (n > 0 && rate > 0) ...[
            const SizedBox(height: 12),
            Text('মোট ${bnTaka(n * rate)}',
                style: AppFonts.number(size: 22, color: AppColors.green), textAlign: TextAlign.end),
          ],
        ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('বাতিল')),
        FilledButton(onPressed: _save, child: const Text('সেভ করুন')),
      ],
    );
  }
}

/// Adds a running cost (electricity, labour…) to a hatch batch.
Future<void> showHatchCostDialog(BuildContext context, {required HatchBatch hatch}) {
  return showDialog<void>(context: context, builder: (_) => _CostDialog(hatch: hatch));
}

class _CostDialog extends ConsumerStatefulWidget {
  const _CostDialog({required this.hatch});
  final HatchBatch hatch;

  @override
  ConsumerState<_CostDialog> createState() => _CostDialogState();
}

class _CostDialogState extends ConsumerState<_CostDialog> {
  static const _categories = [
    ExpenseCategory.electricity,
    ExpenseCategory.fuel,
    ExpenseCategory.labour,
    ExpenseCategory.transport,
    ExpenseCategory.eggPurchase,
    ExpenseCategory.other,
  ];
  final _amount = TextEditingController();
  ExpenseCategory _cat = ExpenseCategory.electricity;
  DateTime _date = dateOnly(DateTime.now());

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final amount = parseBnNum(_amount.text) ?? 0;
    if (amount <= 0) return showToast(context, 'টাকার পরিমাণ লিখুন');
    await ref.read(hatchRepoProvider).addCost(widget.hatch, _cat, amount, _date);
    if (!mounted) return;
    Navigator.pop(context);
    showToast(context, '${_cat.label} খরচ যোগ হয়েছে');
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.cream,
      title: Text('হ্যাচের খরচ', style: AppFonts.heading(size: 24)),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final c in _categories)
              Pill(c.label, small: true, selected: _cat == c, onTap: () => setState(() => _cat = c)),
          ]),
          const SizedBox(height: 12),
          Field(label: 'টাকা', child: KInput(controller: _amount, number: true, prefix: '৳', autofocus: true)),
          const SizedBox(height: 10),
          Field(
            label: 'তারিখ',
            child: PickerBox(
              text: bnDate(_date),
              onTap: () async {
                final d = await pickPastDate(context, _date);
                if (d != null) setState(() => _date = dateOnly(d));
              },
            ),
          ),
        ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('বাতিল')),
        FilledButton(onPressed: _save, child: const Text('যোগ করুন')),
      ],
    );
  }
}
