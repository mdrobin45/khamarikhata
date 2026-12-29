import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../core/bn.dart';
import '../../core/domain.dart';
import '../../data/models/models.dart';
import '../../data/repositories/repositories.dart';
import '../../state/providers.dart';
import '../../widgets/batch_picker.dart';
import '../../widgets/ui.dart';

/// Add a sale or other income (design: AddIncome.html).
class AddIncomeScreen extends ConsumerStatefulWidget {
  const AddIncomeScreen({super.key, this.batchId, this.category});
  final String? batchId;
  final IncomeCategory? category;

  @override
  ConsumerState<AddIncomeScreen> createState() => _AddIncomeScreenState();
}

class _AddIncomeScreenState extends ConsumerState<AddIncomeScreen> {
  late String? _batchId = widget.batchId;
  late IncomeCategory _category = widget.category ?? IncomeCategory.birds;
  DateTime _date = dateOnly(DateTime.now());
  PaymentMethod _payment = PaymentMethod.cash;
  EggUnit _eggUnit = EggUnit.tray;
  bool _perKg = true;
  String? _eggKind;
  bool _amountEdited = false;
  bool _saving = false;
  List<String> _recentBuyers = const [];

  final _count = TextEditingController();
  final _weight = TextEditingController();
  final _qty = TextEditingController();
  final _rate = TextEditingController();
  final _amount = TextEditingController();
  final _buyer = TextEditingController();
  final _notes = TextEditingController();

  @override
  void initState() {
    super.initState();
    ref.read(financeRepoProvider).recentBuyers().then((r) {
      if (mounted) setState(() => _recentBuyers = r);
    });
  }

  @override
  void dispose() {
    for (final c in [_count, _weight, _qty, _rate, _amount, _buyer, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  bool get _isBirds =>
      _category == IncomeCategory.birds ||
      _category == IncomeCategory.spentHens ||
      _category == IncomeCategory.companyPickup;
  bool get _isEggs => _category == IncomeCategory.eggs;
  bool get _isChicks => _category == IncomeCategory.chicks;
  bool get _noMoney => _category == IncomeCategory.companyPickup;
  bool get _amountOnly => !_isBirds && !_isEggs && !_isChicks;

  int? get _eggPieces {
    final q = parseBnNum(_qty.text);
    return q == null ? null : (q * _eggUnit.pieces).round();
  }

  /// Amount computed from quantity × rate, or null if not enough input.
  double? get _computed {
    final rate = parseBnNum(_rate.text);
    if (rate == null) return null;
    if (_isBirds) {
      final base = _perKg ? parseBnNum(_weight.text) : parseBnNum(_count.text);
      return base == null ? null : base * rate;
    }
    if (_isEggs || _isChicks) {
      final q = _isEggs ? parseBnNum(_qty.text) : parseBnNum(_count.text);
      return q == null ? null : q * rate;
    }
    return null;
  }

  void _recalc() {
    final c = _computed;
    if (!_amountEdited && c != null) {
      _amount.text = c == c.roundToDouble() ? c.round().toString() : c.toStringAsFixed(2);
    }
    setState(() {});
  }

  void _setCategory(IncomeCategory c) {
    setState(() {
      _category = c;
      _amountEdited = false;
      _amount.clear();
      _rate.clear();
    });
  }

  Future<void> _save(int eggStock) async {
    final amount = _noMoney ? 0.0 : (parseBnNum(_amount.text) ?? 0);
    final count = parseBnInt(_count.text);
    if (!_noMoney && amount <= 0) return showToast(context, 'মোট টাকা লিখুন');
    if (_isBirds && (count == null || count <= 0)) return showToast(context, 'কয়টি পাখি লিখুন');
    if (_isEggs) {
      final p = _eggPieces ?? 0;
      if (p <= 0) return showToast(context, 'কত ডিম বিক্রি হলো লিখুন');
      if (p > eggStock && eggStock >= 0) {
        final ok = await showDialog<bool>(
          context: context,
          builder: (c) => AlertDialog(
            backgroundColor: AppColors.cream,
            content: Text('স্টকে ${bnNum(eggStock)} পিস আছে, কিন্তু ${bnNum(p)} পিস বিক্রি লিখছেন। তবুও সেভ করবেন?',
                style: AppFonts.body()),
            actions: [
              TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('না')),
              TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('হ্যাঁ')),
            ],
          ),
        );
        if (ok != true) return;
      }
    }
    if (!mounted) return;
    setState(() => _saving = true);
    final income = Income(
      id: newId(),
      batchId: _batchId,
      date: _date,
      category: _category,
      quantity: _isEggs ? parseBnNum(_qty.text) : (count?.toDouble()),
      unit: _isEggs ? _eggUnit.label : (_isBirds || _isChicks ? 'টি' : null),
      pieces: _isEggs ? _eggPieces : null,
      birdCount: _isBirds ? count : null,
      weightKg: _isBirds ? parseBnNum(_weight.text) : null,
      rate: parseBnNum(_rate.text),
      amount: amount,
      buyer: _buyer.text,
      paymentMethod: _payment,
      eggKind: _isEggs ? _eggKind : null,
      notes: _notes.text,
    );
    await ref.read(financeRepoProvider).saveIncome(income);
    if (!mounted) return;
    showToast(context, 'বিক্রি সেভ হয়েছে');
    context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final batches = ref.watch(batchesProvider).valueOrNull ?? const <Batch>[];
    final eggStock = ref.watch(eggStockProvider).valueOrNull ?? 0;
    final batch = batches.where((b) => b.id == _batchId).firstOrNull;
    final contract = batch?.isContract ?? false;

    final categories = <IncomeCategory>[
      if (contract) ...[IncomeCategory.companyPayment, IncomeCategory.companyPickup] else IncomeCategory.birds,
      if (batch == null || batch.birdType.eggs) IncomeCategory.eggs,
      IncomeCategory.chicks,
      if (batch == null || batch.birdType == BirdType.layer) IncomeCategory.spentHens,
      IncomeCategory.manure,
      IncomeCategory.sacks,
      IncomeCategory.other,
    ];
    if (!categories.contains(_category)) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _setCategory(categories.first));
    }
    final amount = parseBnNum(_amount.text) ?? 0;

    return Scaffold(
      appBar: const GreenBar(title: 'বিক্রি / আয় যোগ'),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('কী বিক্রি করলেন?', style: AppFonts.heading(size: 20, color: AppColors.text)),
          const SizedBox(height: 8),
          PillGroup<IncomeCategory>(
            options: categories,
            labelOf: (c) => c.label,
            isSelected: (c) => c == _category,
            onTap: _setCategory,
          ),
          const SizedBox(height: 14),

          KCard(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
            child: Column(children: [
              FormRow(
                icon: Icons.layers_outlined,
                label: 'কোন ব্যাচ',
                labelWidth: 120,
                child: PickerBox(
                  text: batch?.name ?? 'সাধারণ (ব্যাচ ছাড়া)',
                  onTap: () async {
                    final id = await pickBatch(context, batches: batches, selectedId: _batchId ?? '', allowGeneral: true);
                    if (id != null) setState(() => _batchId = id.isEmpty ? null : id);
                  },
                ),
              ),
              FormRow(
                icon: Icons.calendar_today_outlined,
                label: 'তারিখ',
                labelWidth: 120,
                last: true,
                child: PickerBox(
                  text: bnRelativeDay(_date) == 'আজ' ? 'আজ, ${bnDateShort(_date)}' : bnDate(_date),
                  highlight: isSameDay(_date, DateTime.now()),
                  onTap: () async {
                    final d = await pickPastDate(context, _date);
                    if (d != null) setState(() => _date = dateOnly(d));
                  },
                ),
              ),
            ]),
          ),
          const SizedBox(height: 14),

          if (!_amountOnly)
            KCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(child: Text('পরিমাণ ও দর', style: AppFonts.heading(size: 21))),
                  if (_isEggs) Tag('স্টকে ${bnNum(eggStock)} পিস', tone: Tone.yellow),
                ]),
                const SizedBox(height: 10),
                if (_isEggs) ..._eggFields() else if (_isBirds) ..._birdFields() else ..._chickFields(),
              ]),
            ),

          if (_noMoney) ...[
            const SizedBox(height: 12),
            KCard(
              style: CardStyle.tinted,
              padding: const EdgeInsets.all(12),
              child: Text('মুরগি কোম্পানি নিয়ে গেলে সংখ্যা ও ওজন রেকর্ড হবে, আয় হিসেবে নয়।',
                  style: AppFonts.body(size: 14)),
            ),
          ] else ...[
            const SizedBox(height: 14),
            KCard(
              style: CardStyle.tinted,
              child: Row(children: [
                Expanded(
                  child: Text(_category == IncomeCategory.companyPayment ? 'কোম্পানির পেমেন্ট' : 'মোট টাকা',
                      style: AppFonts.heading(size: 20, color: AppColors.text)),
                ),
                SizedBox(
                  width: 170,
                  child: KInput(
                    controller: _amount,
                    number: true,
                    prefix: '৳',
                    big: true,
                    textColor: AppColors.green,
                    onChanged: (_) => setState(() => _amountEdited = true),
                  ),
                ),
              ]),
            ),
            if (amount > 0)
              Padding(
                padding: const EdgeInsets.only(top: 4, left: 4),
                child: Text(bnTaka(amount), style: AppFonts.muted(size: 13)),
              ),
          ],

          if (_isEggs) ...[
            const SizedBox(height: 14),
            Text('ডিমের ধরন (ঐচ্ছিক)', style: AppFonts.body(weight: FontWeight.w700, color: AppColors.textLabel)),
            const SizedBox(height: 8),
            PillGroup<String>(
              options: const ['খাওয়ার ডিম', 'ফোটানোর ডিম'],
              labelOf: (k) => k,
              isSelected: (k) => k == _eggKind,
              onTap: (k) => setState(() => _eggKind = _eggKind == k ? null : k),
            ),
          ],

          if (!_noMoney && _category != IncomeCategory.companyPayment) ...[
            const SizedBox(height: 14),
            Field(
              label: 'ক্রেতা',
              child: KInput(controller: _buyer, icon: Icons.person_outline),
            ),
            if (_recentBuyers.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Wrap(spacing: 6, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
                  Text('আগের:', style: AppFonts.muted(size: 13)),
                  for (final r in _recentBuyers)
                    InkWell(
                      onTap: () => setState(() => _buyer.text = r),
                      borderRadius: BorderRadius.circular(999),
                      child: Tag(r),
                    ),
                ]),
              ),
          ],
          if (!_noMoney) ...[
            const SizedBox(height: 14),
            Text('পেমেন্টের ধরন', style: AppFonts.heading(size: 20, color: AppColors.text)),
            const SizedBox(height: 8),
            PillGroup<PaymentMethod>(
              options: PaymentMethod.values,
              labelOf: (p) => p.label,
              isSelected: (p) => p == _payment,
              onTap: (p) => setState(() => _payment = p),
            ),
          ],
          const SizedBox(height: 14),
          KInput(controller: _notes, icon: Icons.edit_outlined, hint: 'নোট (ঐচ্ছিক)'),
          const SizedBox(height: 8),
        ],
      ),
      bottomNavigationBar: FootBar(children: [
        KButton(
          label: _noMoney ? 'রেকর্ড সেভ করুন' : 'বিক্রি সেভ করুন',
          icon: Icons.save_outlined,
          onPressed: _saving ? null : () => _save(eggStock),
        ),
      ]),
    );
  }

  List<Widget> _eggFields() {
    final pieces = _eggPieces;
    return [
      Segmented<EggUnit>(
        options: EggUnit.values,
        labelOf: (u) => u.label,
        selected: _eggUnit,
        square: true,
        height: 44,
        onChanged: (u) {
          _eggUnit = u;
          _recalc();
        },
      ),
      const SizedBox(height: 10),
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
          child: Field(
            label: 'কত ${_eggUnit == EggUnit.piece ? 'পিস' : _eggUnit == EggUnit.hali ? 'হালি' : 'ট্রে'}',
            child: KInput(controller: _qty, number: true, onChanged: (_) => _recalc()),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Field(
            label: 'প্রতি ${_eggUnit == EggUnit.piece ? 'পিস' : _eggUnit == EggUnit.hali ? 'হালি' : 'ট্রে'} দর',
            child: KInput(controller: _rate, number: true, prefix: '৳', onChanged: (_) => _recalc()),
          ),
        ),
      ]),
      if (pieces != null && pieces > 0 && _eggUnit != EggUnit.piece) ...[
        const SizedBox(height: 6),
        Text('= ${bnNum(pieces)} পিস ডিম', style: AppFonts.muted(size: 13)),
      ],
    ];
  }

  List<Widget> _birdFields() {
    return [
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
          child: Field(
            label: 'কয়টি',
            required: true,
            child: KInput(controller: _count, number: true, decimal: false, suffix: 'টি', onChanged: (_) => _recalc()),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Field(
            label: 'মোট ওজন',
            child: KInput(controller: _weight, number: true, suffix: 'কেজি', onChanged: (_) => _recalc()),
          ),
        ),
      ]),
      if (!_noMoney) ...[
        const SizedBox(height: 10),
        Segmented<bool>(
          options: const [true, false],
          labelOf: (k) => k ? 'কেজি দরে' : 'পিস দরে',
          selected: _perKg,
          square: true,
          height: 44,
          onChanged: (v) {
            _perKg = v;
            _recalc();
          },
        ),
        const SizedBox(height: 10),
        Field(
          label: _perKg ? 'প্রতি কেজি দর' : 'প্রতি পিস দর',
          child: KInput(controller: _rate, number: true, prefix: '৳', onChanged: (_) => _recalc()),
        ),
      ],
    ];
  }

  List<Widget> _chickFields() {
    return [
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
          child: Field(
            label: 'কয়টি',
            child: KInput(controller: _count, number: true, decimal: false, suffix: 'টি', onChanged: (_) => _recalc()),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Field(
            label: 'প্রতি পিস দর',
            child: KInput(controller: _rate, number: true, prefix: '৳', onChanged: (_) => _recalc()),
          ),
        ),
      ]),
    ];
  }
}
