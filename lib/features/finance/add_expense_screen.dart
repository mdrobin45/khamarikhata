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

/// Add an expense (design: AddExpense.html).
class AddExpenseScreen extends ConsumerStatefulWidget {
  const AddExpenseScreen({super.key, this.batchId, this.category});
  final String? batchId;
  final ExpenseCategory? category;

  @override
  ConsumerState<AddExpenseScreen> createState() => _AddExpenseScreenState();
}

class _AddExpenseScreenState extends ConsumerState<AddExpenseScreen> {
  /// '' = general farm expense.
  late String _batchId = widget.batchId ?? '';
  DateTime _date = dateOnly(DateTime.now());
  late ExpenseCategory _category = widget.category ?? ExpenseCategory.feed;
  String? _feedType;
  PaymentMethod _payment = PaymentMethod.cash;
  bool _companySupplied = false;
  bool _amountEdited = false;
  bool _saving = false;
  List<String> _recent = const [];

  final _amount = TextEditingController();
  final _supplier = TextEditingController();
  final _qty = TextEditingController();
  final _unitPrice = TextEditingController();
  final _notes = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadRecent();
  }

  @override
  void dispose() {
    for (final c in [_amount, _supplier, _qty, _unitPrice, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _loadRecent() async {
    final r = await ref.read(financeRepoProvider).recentSuppliers(_category);
    if (mounted) setState(() => _recent = r);
  }

  bool get _isFeed => _category == ExpenseCategory.feed;
  bool get _hasQty =>
      _isFeed || _category == ExpenseCategory.medicine || _category == ExpenseCategory.vaccine;

  void _recalc() {
    final q = parseBnNum(_qty.text);
    final p = parseBnNum(_unitPrice.text);
    if (!_amountEdited && q != null && p != null) {
      final total = q * p;
      _amount.text = total == total.roundToDouble() ? total.round().toString() : total.toStringAsFixed(2);
    }
    setState(() {});
  }

  Future<void> _save(Batch? batch, double bagKg) async {
    final amount = parseBnNum(_amount.text) ?? 0;
    if (amount <= 0 && !_companySupplied) return showToast(context, 'টাকার পরিমাণ লিখুন');
    if (_companySupplied && amount <= 0 && (parseBnNum(_qty.text) ?? 0) <= 0) {
      return showToast(context, 'পরিমাণ লিখুন');
    }
    setState(() => _saving = true);
    final qty = parseBnNum(_qty.text);
    final e = Expense(
      id: newId(),
      batchId: _batchId.isEmpty ? null : _batchId,
      date: _date,
      category: _category,
      amount: amount,
      quantity: _hasQty ? qty : null,
      unit: _isFeed ? 'বস্তা' : null,
      unitPrice: _hasQty ? parseBnNum(_unitPrice.text) : null,
      feedKg: _isFeed && qty != null ? qty * bagKg : null,
      supplier: _supplier.text,
      paymentMethod: _payment,
      isCompanySupplied: _companySupplied,
      notes: _notes.text,
      feedType: _isFeed ? _feedType : null,
    );
    await ref.read(financeRepoProvider).saveExpense(e);
    if (!mounted) return;
    showToast(context, 'খরচ সেভ হয়েছে');
    context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final batches = ref.watch(batchesProvider).valueOrNull ?? const <Batch>[];
    final bagKg = ref.watch(sessionProvider).bagKg;
    final batch = batches.where((b) => b.id == _batchId).firstOrNull;
    final companyOption = (batch?.isContract ?? false) &&
        (_category == ExpenseCategory.feed || _category == ExpenseCategory.medicine);
    final amount = parseBnNum(_amount.text) ?? 0;
    final qty = parseBnNum(_qty.text);
    final price = parseBnNum(_unitPrice.text);

    return Scaffold(
      appBar: const GreenBar(title: 'খরচ যোগ', color: AppColors.redDark),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Amount
          KCard(
            style: CardStyle.red,
            child: Column(children: [
              Text(_companySupplied ? 'টাকার পরিমাণ (ঐচ্ছিক)' : 'টাকার পরিমাণ',
                  style: AppFonts.body(size: 15, weight: FontWeight.w600, color: AppColors.textSub)),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Text('৳', style: AppFonts.number(size: 40, color: AppColors.redDark)),
                const SizedBox(width: 4),
                IntrinsicWidth(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minWidth: 80),
                    child: TextField(
                      controller: _amount,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      inputFormatters: [AsciiDigitsFormatter()],
                      textAlign: TextAlign.center,
                      style: AppFonts.number(size: 44, color: AppColors.redDark),
                      decoration: InputDecoration(
                        border: InputBorder.none,
                        hintText: '০',
                        hintStyle: AppFonts.number(size: 44, color: const Color(0xFFE2B3AA)),
                      ),
                      onChanged: (_) => setState(() => _amountEdited = true),
                    ),
                  ),
                ),
              ]),
              if (amount > 0) Text(bnTaka(amount), style: AppFonts.muted(size: 13)),
              if (_hasQty && qty != null && price != null && !_amountEdited)
                Container(
                  margin: const EdgeInsets.only(top: 6),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  decoration: BoxDecoration(color: AppColors.redTag, borderRadius: BorderRadius.circular(999)),
                  child: Text(
                    '${bnNum(qty)} ${_isFeed ? 'বস্তা' : ''} × ${bnTaka(price)} থেকে হিসাব',
                    style: AppFonts.body(size: 13, weight: FontWeight.w600, color: AppColors.redTagText),
                  ),
                ),
            ]),
          ),
          const SizedBox(height: 12),

          // Batch and date
          KCard(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              FormRow(
                icon: Icons.layers_outlined,
                label: 'কোন ব্যাচ',
                labelWidth: 120,
                child: PickerBox(
                  text: batch?.name ?? 'সাধারণ খামার খরচ',
                  onTap: () async {
                    final id = await pickBatch(context, batches: batches, selectedId: _batchId, allowGeneral: true);
                    if (id != null) {
                      setState(() {
                        _batchId = id;
                        _companySupplied = false;
                      });
                    }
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
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text('ব্যাচের বাইরে হলে "সাধারণ খামার খরচ" বাছাই করুন', style: AppFonts.muted(size: 13)),
              ),
            ]),
          ),
          const SizedBox(height: 14),

          // Category grid
          Text('ক্যাটাগরি', style: AppFonts.heading(size: 20, color: AppColors.text)),
          const SizedBox(height: 8),
          GridView.count(
            crossAxisCount: 4,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            childAspectRatio: 1.05,
            children: [
              for (final c in ExpenseCategory.pickable)
                _CategoryTile(
                  icon: c.icon,
                  label: c.label,
                  selected: c == _category,
                  onTap: () {
                    setState(() {
                      _category = c;
                      _companySupplied = false;
                    });
                    _loadRecent();
                  },
                ),
            ],
          ),
          const SizedBox(height: 14),

          if (companyOption) ...[
            KCard(
              style: _companySupplied ? CardStyle.selected : CardStyle.normal,
              padding: const EdgeInsets.all(12),
              onTap: () => setState(() => _companySupplied = !_companySupplied),
              child: Row(children: [
                CheckBox30(checked: _companySupplied),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('কোম্পানি দিয়েছে', style: AppFonts.body(weight: FontWeight.w700)),
                    Text('আপনার খরচে যোগ হবে না, শুধু পরিমাণ রেকর্ড হবে', style: AppFonts.muted(size: 13)),
                  ]),
                ),
              ]),
            ),
            const SizedBox(height: 12),
          ],

          if (_hasQty) ...[
            KCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Circ(
                    asset: _isFeed ? 'assets/svg/sack.svg' : 'assets/svg/vial.svg',
                    size: 44,
                  ),
                  const SizedBox(width: 10),
                  Text(_isFeed ? 'খাবারের তথ্য' : '${_category.label}ের তথ্য', style: AppFonts.heading(size: 21)),
                ]),
                const SizedBox(height: 6),
                FormRow(
                  icon: Icons.storefront_outlined,
                  label: _isFeed ? 'কোম্পানি' : 'নাম / দোকান',
                  labelWidth: 120,
                  child: KInput(controller: _supplier),
                ),
                if (_recent.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Wrap(spacing: 6, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
                      Text('আগের:', style: AppFonts.muted(size: 13)),
                      for (final r in _recent)
                        InkWell(
                          onTap: () => setState(() => _supplier.text = r),
                          borderRadius: BorderRadius.circular(999),
                          child: Tag(r),
                        ),
                    ]),
                  ),
                if (_isFeed)
                  FormRow(
                    icon: Icons.category_outlined,
                    label: 'খাবারের ধরন',
                    labelWidth: 120,
                    child: Wrap(spacing: 6, runSpacing: 6, children: [
                      for (final t in feedTypes)
                        Pill(t,
                            small: true,
                            selected: _feedType == t,
                            onTap: () => setState(() => _feedType = _feedType == t ? null : t)),
                    ]),
                  ),
                FormRow(
                  icon: Icons.inventory_2_outlined,
                  label: _isFeed ? 'বস্তা সংখ্যা' : 'পরিমাণ',
                  labelWidth: 120,
                  child: KInput(controller: _qty, number: true, suffix: _isFeed ? 'বস্তা' : null, onChanged: (_) => _recalc()),
                ),
                FormRow(
                  icon: Icons.payments_outlined,
                  label: _isFeed ? 'প্রতি বস্তা' : 'প্রতি একক',
                  labelWidth: 120,
                  last: true,
                  child: KInput(controller: _unitPrice, number: true, prefix: '৳', onChanged: (_) => _recalc()),
                ),
                if (_isFeed && qty != null && qty > 0)
                  Container(
                    margin: const EdgeInsets.only(top: 8),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(color: AppColors.greenTint, borderRadius: BorderRadius.circular(12)),
                    child: Row(children: [
                      const Icon(Icons.check, color: AppColors.greenMid, size: 20),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'খাবারের স্টকে ${bnNum(qty)} বস্তা (${bnNum(qty * bagKg)} কেজি) যোগ হবে',
                          style: AppFonts.body(size: 14),
                        ),
                      ),
                    ]),
                  ),
              ]),
            ),
            const SizedBox(height: 14),
          ],

          if (!_companySupplied) ...[
            Text('পেমেন্টের ধরন', style: AppFonts.heading(size: 20, color: AppColors.text)),
            const SizedBox(height: 8),
            PillGroup<PaymentMethod>(
              options: PaymentMethod.values,
              labelOf: (p) => p.label,
              isSelected: (p) => p == _payment,
              onTap: (p) => setState(() => _payment = p),
            ),
            const SizedBox(height: 14),
          ],
          KInput(controller: _notes, icon: Icons.edit_outlined, hint: 'নোট (ঐচ্ছিক)'),
          const SizedBox(height: 8),
        ],
      ),
      bottomNavigationBar: FootBar(children: [
        KButton(
          label: 'খরচ সেভ করুন',
          icon: Icons.save_outlined,
          style: BtnStyle.dangerSolid,
          onPressed: _saving ? null : () => _save(batch, bagKg),
        ),
      ]),
    );
  }
}

class _CategoryTile extends StatelessWidget {
  const _CategoryTile({required this.icon, required this.label, required this.selected, required this.onTap});
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(14);
    return Material(
      color: selected ? AppColors.redSoft : AppColors.paper,
      borderRadius: radius,
      child: InkWell(
        borderRadius: radius,
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            borderRadius: radius,
            border: Border.all(color: selected ? AppColors.red : AppColors.border, width: selected ? 2 : 1.5),
          ),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(icon, color: selected ? AppColors.redDark : AppColors.text, size: 26),
            const SizedBox(height: 4),
            Text(label,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppFonts.body(
                    size: 13,
                    weight: FontWeight.w600,
                    height: 1.15,
                    color: selected ? AppColors.redDark : AppColors.text)),
          ]),
        ),
      ),
    );
  }
}
