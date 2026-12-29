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
import 'vaccine_sheets.dart';

enum _Filter { all, upcoming, done }

/// "ভ্যাকসিন ও ঔষধ" (designs: Vaccines.html, Medication.html).
class VaccinesScreen extends ConsumerStatefulWidget {
  const VaccinesScreen({super.key, this.batchId, this.medication = false});
  final String? batchId;

  /// Open on the medication tab.
  final bool medication;

  @override
  ConsumerState<VaccinesScreen> createState() => _VaccinesScreenState();
}

class _VaccinesScreenState extends ConsumerState<VaccinesScreen> {
  late bool _medTab = widget.medication;
  late String? _batchId = widget.batchId;
  _Filter _filter = _Filter.all;

  /// Picks a batch when none was given: one with a dose due, else the first active.
  void _ensureBatch(List<Batch> active, List<Vaccination> allVaccines) {
    if (_batchId != null && active.any((b) => b.id == _batchId)) return;
    final today = DateTime.now();
    final dueBatchIds = allVaccines.where((v) => v.isDue(today)).map((v) => v.batchId).toSet();
    final pick = active.where((b) => dueBatchIds.contains(b.id)).firstOrNull ?? active.firstOrNull;
    _batchId = pick?.id;
  }

  @override
  Widget build(BuildContext context) {
    final batches = ref.watch(batchesProvider).valueOrNull ?? const <Batch>[];
    final active = batches.where((b) => b.isActive).toList();
    final allVaccines = ref.watch(allVaccinationsProvider).valueOrNull ?? const <Vaccination>[];
    // A closed batch opened from its detail page can still be viewed.
    final given = batches.where((b) => b.id == widget.batchId).firstOrNull;
    _ensureBatch(given != null && !given.isActive ? [given, ...active] : active, allVaccines);
    final batch = batches.where((b) => b.id == _batchId).firstOrNull;

    final vaccines = batch == null
        ? const <Vaccination>[]
        : (ref.watch(batchVaccinationsProvider(batch.id)).valueOrNull ?? const <Vaccination>[]);
    final doneCount = vaccines.where((v) => v.status == VaccineStatus.done).length;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppColors.cream,
        foregroundColor: AppColors.green,
        centerTitle: true,
        toolbarHeight: 64,
        title: Text('ভ্যাকসিন ও ঔষধ', style: AppFonts.heading(size: 28, weight: FontWeight.w800)),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        children: [
          Segmented<bool>(
            options: const [false, true],
            labelOf: (m) => m ? 'ঔষধ' : 'ভ্যাকসিন',
            selected: _medTab,
            onChanged: (m) => setState(() => _medTab = m),
          ),
          const SizedBox(height: 12),
          KCard(
            padding: const EdgeInsets.all(12),
            onTap: () async {
              final id = await pickBatch(context, batches: batches, selectedId: _batchId);
              if (id != null) setState(() => _batchId = id);
            },
            child: Row(children: [
              if (batch != null) PicTile(batch.birdType.asset, size: 52) else const Sq(icon: Icons.flutter_dash),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(batch?.name ?? 'ব্যাচ বাছাই করুন', style: AppFonts.heading(size: 20)),
                  if (batch != null)
                    Text(
                      _medTab
                          ? bnAge(batch.ageDays())
                          : '${bnAge(batch.ageDays())} · ${bnDigits(vaccines.length)}টির মধ্যে ${bnDigits(doneCount)}টি দেওয়া',
                      style: AppFonts.muted(size: 13),
                    ),
                ]),
              ),
              const Icon(Icons.keyboard_arrow_down, color: AppColors.text, size: 28),
            ]),
          ),
          const SizedBox(height: 12),
          if (batch == null)
            const EmptyState(
              asset: 'assets/svg/vial.svg',
              title: 'কোনো চলমান ব্যাচ নেই',
              message: 'ব্যাচ খুললে ভ্যাকসিনের সময়সূচি নিজে থেকেই তৈরি হবে',
            )
          else if (_medTab)
            _MedicationTab(batch: batch)
          else
            _vaccineTab(batch, vaccines, doneCount),
        ],
      ),
    );
  }

  Widget _vaccineTab(Batch batch, List<Vaccination> vaccines, int doneCount) {
    final today = dateOnly(DateTime.now());
    final dueToday = vaccines.where((v) => v.isDue(today)).length;
    final upcoming = vaccines.where((v) => v.isPending).length;
    final list = switch (_filter) {
      _Filter.all => vaccines,
      _Filter.upcoming => vaccines.where((v) => v.isPending).toList(),
      _Filter.done => vaccines.where((v) => v.status == VaccineStatus.done).toList(),
    };
    final hasTemplates = (defaultVaccineSchedules[batch.birdType] ?? const []).isNotEmpty;

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (vaccines.isNotEmpty) ...[
        Row(children: [
          Expanded(child: ProgressBar5(vaccines.isEmpty ? 0 : doneCount / vaccines.length)),
          if (dueToday > 0) ...[
            const SizedBox(width: 10),
            Tag('আজ ${bnDigits(dueToday)}টি', tone: Tone.yellow),
          ],
        ]),
        const SizedBox(height: 12),
        Wrap(spacing: 8, runSpacing: 8, children: [
          Pill('সব (${bnDigits(vaccines.length)})',
              selected: _filter == _Filter.all, onTap: () => setState(() => _filter = _Filter.all)),
          Pill('আসন্ন (${bnDigits(upcoming)})',
              selected: _filter == _Filter.upcoming, onTap: () => setState(() => _filter = _Filter.upcoming)),
          Pill('দেওয়া হয়েছে (${bnDigits(doneCount)})',
              selected: _filter == _Filter.done, onTap: () => setState(() => _filter = _Filter.done)),
        ]),
        const SizedBox(height: 12),
        for (final v in list) ...[
          _VaccineCard(
            vaccine: v,
            batch: batch,
            onTap: () => showVaccineDoneSheet(context, vaccine: v, batch: batch),
            onLongPress: () => showVaccineEditDialog(context, batch: batch, existing: v),
          ),
          const SizedBox(height: 10),
        ],
      ] else
        KCard(
          child: Column(children: [
            const Svg('assets/svg/vial.svg', size: 72),
            const SizedBox(height: 8),
            Text('এই ব্যাচে কোনো ভ্যাকসিন নেই', style: AppFonts.heading(size: 20)),
            const SizedBox(height: 4),
            Text(
              hasTemplates
                  ? '${batch.birdType.shortLabel}-এর সাধারণ সময়সূচি যোগ করতে পারেন'
                  : 'ডাক্তারের পরামর্শ অনুযায়ী নিজে যোগ করুন',
              textAlign: TextAlign.center,
              style: AppFonts.muted(size: 14),
            ),
            if (hasTemplates) ...[
              const SizedBox(height: 12),
              KButton(
                label: 'সাধারণ সময়সূচি যোগ করুন',
                small: true,
                icon: Icons.playlist_add,
                onPressed: () async {
                  final n = await ref.read(vaccineRepoProvider).createDefaults(batch);
                  if (mounted) showToast(context, '${bnDigits(n)}টি ভ্যাকসিন যোগ হয়েছে');
                },
              ),
            ],
          ]),
        ),
      const SizedBox(height: 4),
      KButton(
        label: 'ভ্যাকসিন যোগ করুন',
        style: BtnStyle.light,
        small: true,
        icon: Icons.add,
        onPressed: () => showVaccineEditDialog(context, batch: batch),
      ),
      const SizedBox(height: 14),
      Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: AppColors.greenTint, borderRadius: BorderRadius.circular(14)),
        child: Row(children: [
          const Icon(Icons.notifications_none, color: AppColors.greenMid),
          const SizedBox(width: 8),
          Expanded(
            child: Text('নির্ধারিত দিনের আগের সন্ধ্যায় ও সেদিন সকালে মনে করিয়ে দেবে',
                style: AppFonts.body(size: 14)),
          ),
        ]),
      ),
      const SizedBox(height: 8),
      Text(
        'এটি সাধারণ নির্দেশিকা, আপনার এলাকার ভেটেরিনারি ডাক্তারের পরামর্শ নিন। '
        'কার্ডে চাপ দিয়ে ধরে রাখলে এডিট বা মুছে ফেলা যাবে।',
        style: AppFonts.muted(size: 13),
      ),
    ]);
  }
}

class _VaccineCard extends StatelessWidget {
  const _VaccineCard({required this.vaccine, required this.batch, required this.onTap, required this.onLongPress});
  final Vaccination vaccine;
  final Batch batch;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    final v = vaccine;
    final today = dateOnly(DateTime.now());
    final isToday = v.isPending && isSameDay(v.dueDate, today);
    final overdue = v.isOverdue(today);
    final skipped = v.status == VaccineStatus.skipped;

    final (String tagText, Tone tagTone, IconData? tagIcon) = switch (v.status) {
      VaccineStatus.done => ('দেওয়া', Tone.green, Icons.check),
      VaccineStatus.skipped => ('বাদ', Tone.red, null),
      VaccineStatus.pending when overdue => ('দেরি হয়েছে', Tone.red, null),
      VaccineStatus.pending when isToday => ('আজ', Tone.yellow, null),
      VaccineStatus.pending => ('বাকি', Tone.grey, null),
    };
    final date = v.status == VaccineStatus.done && v.givenDate != null ? v.givenDate! : v.dueDate;
    final dateText = isSameDay(date, today) ? 'আজ' : bnDateShort(date);
    final sub = [if (v.disease != null) v.disease!, if (v.method != null) v.method!].join(' · ');
    final highlight = isToday || overdue;

    final card = KCard(
      style: highlight ? CardStyle.yellow : CardStyle.normal,
      padding: const EdgeInsets.all(12),
      onTap: onTap,
      child: Column(children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: highlight ? Colors.white : AppColors.tileGreen,
              borderRadius: BorderRadius.circular(14),
            ),
            alignment: Alignment.center,
            child: const Svg('assets/svg/vial.svg', size: 50),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(v.name,
                  style: AppFonts.heading(size: 20, color: skipped ? AppColors.textMuted : AppColors.green)),
              Row(children: [
                const Icon(Icons.calendar_today_outlined, size: 16, color: AppColors.text),
                const SizedBox(width: 6),
                Flexible(
                  child: Text('$dateText · ${bnDigits(v.dayOfAge)} দিন বয়সে', style: AppFonts.body(size: 15)),
                ),
              ]),
              if (sub.isNotEmpty) Text(sub, style: AppFonts.muted(size: 13)),
            ]),
          ),
          Tag(tagText, tone: tagTone, icon: tagIcon),
        ]),
        if (highlight && batch.isActive) ...[
          const SizedBox(height: 10),
          KButton(label: 'দেওয়া হয়েছে চিহ্ন দিন', small: true, icon: Icons.check, onPressed: onTap),
        ],
      ]),
    );
    return Opacity(
      opacity: skipped ? 0.65 : 1,
      child: GestureDetector(onLongPress: onLongPress, child: card),
    );
  }
}

// ---------------------------------------------------------------------------
// Medication tab
// ---------------------------------------------------------------------------

class _MedicationTab extends ConsumerStatefulWidget {
  const _MedicationTab({required this.batch});
  final Batch batch;

  @override
  ConsumerState<_MedicationTab> createState() => _MedicationTabState();
}

class _MedicationTabState extends ConsumerState<_MedicationTab> {
  final _name = TextEditingController();
  final _reason = TextEditingController();
  final _days = TextEditingController(text: '3');
  final _dose = TextEditingController();
  DateTime _start = dateOnly(DateTime.now());
  bool _saving = false;

  @override
  void dispose() {
    for (final c in [_name, _reason, _days, _dose]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (_name.text.trim().isEmpty) return showToast(context, 'ঔষধের নাম লিখুন');
    setState(() => _saving = true);
    await ref.read(medicationRepoProvider).save(Medication(
          id: newId(),
          batchId: widget.batch.id,
          name: _name.text,
          reason: _reason.text,
          startDate: _start,
          days: parseBnInt(_days.text) ?? 1,
          dose: _dose.text,
        ));
    if (!mounted) return;
    setState(() {
      _saving = false;
      _name.clear();
      _reason.clear();
      _dose.clear();
      _days.text = '3';
      _start = dateOnly(DateTime.now());
    });
    FocusScope.of(context).unfocus();
    showToast(context, 'ঔষধের রেকর্ড সেভ হয়েছে');
  }

  Future<void> _delete(Medication m) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: AppColors.cream,
        title: Text('রেকর্ড মুছবেন?', style: AppFonts.heading(size: 22)),
        content: Text(m.name, style: AppFonts.body()),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('না')),
          TextButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('মুছুন', style: TextStyle(color: AppColors.red))),
        ],
      ),
    );
    if (ok == true) await ref.read(medicationRepoProvider).delete(m.id);
  }

  String _range(Medication m) {
    if (m.days <= 1) return bnDateShort(m.startDate);
    final e = m.endDate;
    if (e.month == m.startDate.month) {
      return '${bnDigits(m.startDate.day)}-${bnDigits(e.day)} ${bnMonthsShort[e.month - 1]}';
    }
    return '${bnDateShort(m.startDate)} – ${bnDateShort(e)}';
  }

  @override
  Widget build(BuildContext context) {
    final meds = ref.watch(batchMedicationsProvider(widget.batch.id)).valueOrNull ?? const <Medication>[];
    final today = DateTime.now();

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (widget.batch.isActive) ...[
        const SectionHeader('নতুন ঔষধ প্রয়োগ', icon: Icons.add),
        const SizedBox(height: 10),
        KCard(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
          child: Column(children: [
            FormRow(
              icon: Icons.medication_outlined,
              label: 'ঔষধের নাম',
              labelWidth: 120,
              child: KInput(controller: _name, hint: 'যেমন: ভিটামিন-সি'),
            ),
            FormRow(
              icon: Icons.info_outline,
              label: 'কারণ',
              labelWidth: 120,
              child: KInput(controller: _reason),
            ),
            FormRow(
              icon: Icons.calendar_today_outlined,
              label: 'শুরুর তারিখ',
              labelWidth: 120,
              child: PickerBox(
                text: isSameDay(_start, today) ? 'আজ, ${bnDateShort(_start)}' : bnDate(_start),
                highlight: isSameDay(_start, today),
                onTap: () async {
                  final d = await pickPastDate(context, _start, first: widget.batch.startDate);
                  if (d != null) setState(() => _start = dateOnly(d));
                },
              ),
            ),
            FormRow(
              icon: Icons.schedule,
              label: 'কত দিন',
              labelWidth: 120,
              child: KInput(controller: _days, number: true, decimal: false, suffix: 'দিন'),
            ),
            FormRow(
              icon: Icons.water_drop_outlined,
              label: 'ডোজ',
              labelWidth: 120,
              last: true,
              child: KInput(controller: _dose, hint: 'যেমন: ১ গ্রাম / লিটার পানিতে'),
            ),
          ]),
        ),
        const SizedBox(height: 8),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Icon(Icons.info_outline, size: 18, color: AppColors.textMuted),
          const SizedBox(width: 6),
          Expanded(
            child: Text('খরচ যোগ করতে চাইলে সেভের পর "খরচ যোগ" থেকে ঔষধ ক্যাটাগরি বাছাই করুন',
                style: AppFonts.muted(size: 13)),
          ),
        ]),
        const SizedBox(height: 12),
        KButton(label: 'রেকর্ড সেভ করুন', icon: Icons.save_outlined, onPressed: _saving ? null : _save),
        const SizedBox(height: 18),
      ],
      Text('আগের রেকর্ড', style: AppFonts.heading(size: 22, weight: FontWeight.w800)),
      const SizedBox(height: 8),
      if (meds.isEmpty)
        const KCard(
          child: Center(child: Padding(padding: EdgeInsets.all(8), child: Text('এখনো কোনো ঔষধের রেকর্ড নেই'))),
        )
      else
        KCard(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
          child: Column(children: [
            for (var i = 0; i < meds.length; i++) ...[
              if (i > 0) const RowDivider(),
              InkWell(
                onLongPress: () => _delete(meds[i]),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Row(children: [
                    Sq(
                      icon: Icons.medication_outlined,
                      tone: meds[i].isRunning(today) ? Tone.yellow : Tone.green,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Row(children: [
                          Flexible(
                            child: Text(meds[i].name,
                                style: AppFonts.body(size: 16, weight: FontWeight.w700)),
                          ),
                          if (meds[i].isRunning(today)) ...[
                            const SizedBox(width: 6),
                            const Tag('চলছে', tone: Tone.yellow),
                          ],
                        ]),
                        Text(
                          [
                            _range(meds[i]),
                            '${bnDigits(meds[i].days)} দিন',
                            if (meds[i].reason != null) meds[i].reason!,
                            if (meds[i].dose != null) meds[i].dose!,
                          ].join(' · '),
                          style: AppFonts.muted(size: 13),
                        ),
                      ]),
                    ),
                  ]),
                ),
              ),
            ],
          ]),
        ),
      if (meds.isNotEmpty) ...[
        const SizedBox(height: 6),
        Text('মুছতে রেকর্ডে চাপ দিয়ে ধরে রাখুন', style: AppFonts.muted(size: 12)),
      ],
    ]);
  }
}
