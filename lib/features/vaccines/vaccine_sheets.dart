import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../core/bn.dart';
import '../../core/vaccine_schedules.dart';
import '../../data/models/models.dart';
import '../../data/repositories/repositories.dart';
import '../../state/providers.dart';
import '../../widgets/batch_picker.dart';
import '../../widgets/ui.dart';

/// "ভ্যাকসিন দেওয়া হয়েছে" bottom sheet (design: VaccineDone.html).
/// Mark given (with date, method, optional cost), postpone, skip, or undo.
Future<void> showVaccineDoneSheet(BuildContext context, {required Vaccination vaccine, required Batch batch}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.cream,
    barrierColor: const Color(0x8C0E1E12),
    showDragHandle: true,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    builder: (_) => _VaccineDoneSheet(vaccine: vaccine, batch: batch),
  );
}

class _VaccineDoneSheet extends ConsumerStatefulWidget {
  const _VaccineDoneSheet({required this.vaccine, required this.batch});
  final Vaccination vaccine;
  final Batch batch;

  @override
  ConsumerState<_VaccineDoneSheet> createState() => _VaccineDoneSheetState();
}

class _VaccineDoneSheetState extends ConsumerState<_VaccineDoneSheet> {
  late DateTime _date;
  late String? _method = widget.vaccine.method;
  late bool _companySupplied = widget.batch.isContract;
  final _cost = TextEditingController();
  late final _notes = TextEditingController(text: widget.vaccine.notes ?? '');
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final today = dateOnly(DateTime.now());
    final v = widget.vaccine;
    // Default to the due date if it has passed, otherwise today.
    _date = v.givenDate ?? (v.dueDate.isBefore(today) ? v.dueDate : today);
  }

  @override
  void dispose() {
    _cost.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function(VaccineRepository repo) action, String message) async {
    setState(() => _busy = true);
    await action(ref.read(vaccineRepoProvider));
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    Navigator.of(context).pop();
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _postpone() async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: dateOnly(now).add(const Duration(days: 1)),
      firstDate: dateOnly(now),
      lastDate: dateOnly(now).add(const Duration(days: 365)),
      locale: const Locale('bn', 'BD'),
      helpText: 'কবে দেবেন?',
    );
    if (d == null || !mounted) return;
    await _run((r) => r.postpone(widget.vaccine, widget.batch, d), 'নতুন তারিখ: ${bnDate(d, withYear: false)}');
  }

  @override
  Widget build(BuildContext context) {
    final v = widget.vaccine;
    final b = widget.batch;
    final done = v.status == VaccineStatus.done;
    final methods = {...vaccineMethods.take(3), if (v.method != null) v.method!}.toList();

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(color: AppColors.yellowSoft, borderRadius: BorderRadius.circular(18)),
                alignment: Alignment.center,
                child: const Svg('assets/svg/vial.svg', size: 56),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(v.name, style: AppFonts.heading(size: 24, weight: FontWeight.w800)),
                  Text(
                    [b.name, '${bnDigits(v.dayOfAge)} দিন', if (v.method != null) v.method!].join(' · '),
                    style: AppFonts.muted(size: 14),
                  ),
                ]),
              ),
            ]),
            if (done) ...[
              const SizedBox(height: 10),
              KCard(
                style: CardStyle.tinted,
                padding: const EdgeInsets.all(12),
                child: Row(children: [
                  const Icon(Icons.check_circle, color: AppColors.greenMid),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text('${bnDate(v.givenDate ?? v.dueDate)} তারিখে দেওয়া হয়েছে',
                        style: AppFonts.body(weight: FontWeight.w600)),
                  ),
                ]),
              ),
            ],
            const SizedBox(height: 14),
            KCard(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
              child: Column(children: [
                FormRow(
                  icon: Icons.calendar_today_outlined,
                  label: 'তারিখ',
                  labelWidth: 110,
                  child: PickerBox(
                    text: isSameDay(_date, DateTime.now()) ? 'আজ, ${bnDateShort(_date)}' : bnDate(_date),
                    highlight: isSameDay(_date, DateTime.now()),
                    onTap: () async {
                      final d = await pickPastDate(context, _date, first: b.startDate);
                      if (d != null) setState(() => _date = dateOnly(d));
                    },
                  ),
                ),
                FormRow(
                  icon: Icons.water_drop_outlined,
                  label: 'পদ্ধতি',
                  labelWidth: 110,
                  last: true,
                  child: Wrap(spacing: 6, runSpacing: 6, children: [
                    for (final m in methods)
                      Pill(m, small: true, selected: m == _method, onTap: () => setState(() => _method = m)),
                  ]),
                ),
              ]),
            ),
            if (b.isContract) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFEEF3FA),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFFCFDDF0), width: 1.5),
                ),
                child: InkWell(
                  onTap: () => setState(() => _companySupplied = !_companySupplied),
                  child: Row(children: [
                    const Svg('assets/svg/handshake.svg', size: 44),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('কোম্পানি দিয়েছে',
                            style: AppFonts.heading(size: 18, color: AppColors.blueTagText)),
                        Text('চুক্তির ব্যাচ: আপনার খরচে যোগ হবে না', style: AppFonts.muted(size: 13)),
                      ]),
                    ),
                    CheckBox30(checked: _companySupplied),
                  ]),
                ),
              ),
            ],
            const SizedBox(height: 12),
            Row(children: [
              const Icon(Icons.payments_outlined, color: AppColors.greenMid),
              const SizedBox(width: 8),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('খরচ', style: AppFonts.body(weight: FontWeight.w700)),
                  Text('(ঐচ্ছিক)', style: AppFonts.muted(size: 13)),
                ]),
              ),
              SizedBox(width: 180, child: KInput(controller: _cost, number: true, prefix: '৳', hint: '০')),
            ]),
            const SizedBox(height: 12),
            KInput(controller: _notes, multiline: true, hint: 'নোট: যেমন সকালে পানি বন্ধ রেখে দেওয়া হয়েছে'),
            const SizedBox(height: 16),
            KButton(
              label: done ? 'আপডেট করুন' : 'দেওয়া হয়েছে, সেভ করুন',
              icon: Icons.check,
              onPressed: _busy
                  ? null
                  : () => _run(
                        (r) => r.markDone(
                          v,
                          date: _date,
                          method: _method,
                          cost: parseBnNum(_cost.text),
                          companySupplied: b.isContract && _companySupplied,
                          notes: _notes.text,
                        ),
                        '${v.name} দেওয়া হয়েছে',
                      ),
            ),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(
                child: done || v.status == VaccineStatus.skipped
                    ? KButton(
                        label: 'আবার বাকি করুন',
                        small: true,
                        style: BtnStyle.outline,
                        icon: Icons.undo,
                        onPressed: _busy ? null : () => _run((r) => r.undo(v), 'আবার বাকি করা হয়েছে'),
                      )
                    : KButton(
                        label: 'পরে দেব',
                        small: true,
                        style: BtnStyle.outline,
                        icon: Icons.schedule,
                        onPressed: _busy ? null : _postpone,
                      ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: KButton(
                  label: 'বাদ দিন',
                  small: true,
                  style: BtnStyle.danger,
                  icon: Icons.close,
                  onPressed: _busy || v.status == VaccineStatus.skipped
                      ? null
                      : () => _run((r) => r.skip(v), '${v.name} বাদ দেওয়া হয়েছে'),
                ),
              ),
            ]),
          ]),
        ),
      ),
    );
  }
}

/// Add or edit a schedule entry. Pass [existing] to edit; returns after saving.
Future<void> showVaccineEditDialog(BuildContext context, {required Batch batch, Vaccination? existing}) {
  return showDialog<void>(
    context: context,
    builder: (_) => _VaccineEditDialog(batch: batch, existing: existing),
  );
}

class _VaccineEditDialog extends ConsumerStatefulWidget {
  const _VaccineEditDialog({required this.batch, this.existing});
  final Batch batch;
  final Vaccination? existing;

  @override
  ConsumerState<_VaccineEditDialog> createState() => _VaccineEditDialogState();
}

class _VaccineEditDialogState extends ConsumerState<_VaccineEditDialog> {
  late final _name = TextEditingController(text: widget.existing?.name ?? '');
  late final _disease = TextEditingController(text: widget.existing?.disease ?? '');
  late final _day = TextEditingController(
      text: (widget.existing?.dayOfAge ?? widget.batch.ageDays()).toString());
  late String? _method = widget.existing?.method ?? vaccineMethods.first;

  @override
  void dispose() {
    _name.dispose();
    _disease.dispose();
    _day.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final day = parseBnInt(_day.text);
    if (_name.text.trim().isEmpty) return showToast(context, 'ভ্যাকসিনের নাম লিখুন');
    if (day == null || day < 1) return showToast(context, 'কত দিন বয়সে দেবেন লিখুন');
    final b = widget.batch;
    final e = widget.existing;
    final v = Vaccination(
      id: e?.id ?? newId(),
      createdAt: e?.createdAt,
      batchId: b.id,
      name: _name.text,
      disease: _disease.text,
      dayOfAge: day,
      dueDate: vaccineDueDate(b.startDate, b.startAgeDays, day),
      givenDate: e?.givenDate,
      status: e?.status ?? VaccineStatus.pending,
      method: _method,
      expenseId: e?.expenseId,
      notes: e?.notes,
    );
    await ref.read(vaccineRepoProvider).save(v);
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _delete() async {
    final e = widget.existing;
    if (e == null) return;
    if (e.expenseId != null) {
      await ref.read(financeRepoProvider).deleteExpense(e.expenseId!);
    }
    await ref.read(vaccineRepoProvider).delete(e.id);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final day = parseBnInt(_day.text);
    final due = day == null ? null : vaccineDueDate(widget.batch.startDate, widget.batch.startAgeDays, day);
    return AlertDialog(
      backgroundColor: AppColors.cream,
      title: Text(widget.existing == null ? 'ভ্যাকসিন যোগ করুন' : 'ভ্যাকসিন এডিট',
          style: AppFonts.heading(size: 22)),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Field(label: 'নাম', required: true, child: KInput(controller: _name, hint: 'যেমন: গামবোরো')),
          const SizedBox(height: 10),
          Field(label: 'কোন রোগের জন্য', child: KInput(controller: _disease)),
          const SizedBox(height: 10),
          Field(
            label: 'কত দিন বয়সে',
            required: true,
            helper: due == null ? null : 'তারিখ: ${bnDate(due)}',
            child: KInput(
              controller: _day,
              number: true,
              decimal: false,
              suffix: 'দিন',
              onChanged: (_) => setState(() {}),
            ),
          ),
          const SizedBox(height: 10),
          Text('পদ্ধতি', style: AppFonts.body(weight: FontWeight.w700, color: AppColors.textLabel)),
          const SizedBox(height: 6),
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (final m in vaccineMethods)
              Pill(m, small: true, selected: m == _method, onTap: () => setState(() => _method = m)),
          ]),
        ]),
      ),
      actions: [
        if (widget.existing != null)
          TextButton(
            onPressed: _delete,
            child: const Text('মুছুন', style: TextStyle(color: AppColors.red)),
          ),
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('বাতিল')),
        TextButton(onPressed: _save, child: const Text('সেভ')),
      ],
    );
  }
}
