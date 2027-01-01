import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/bn.dart';
import '../../core/calc.dart';
import '../../data/models/models.dart';
import '../../data/repositories/repositories.dart';
import '../../state/providers.dart';
import '../../widgets/batch_picker.dart';
import '../../widgets/ui.dart';

const hatchMethods = ['মেশিন', 'তুষ', 'মুরগি'];

/// "ডিম বসানো" (design: NewHatch.html).
class NewHatchScreen extends ConsumerStatefulWidget {
  const NewHatchScreen({super.key});

  @override
  ConsumerState<NewHatchScreen> createState() => _NewHatchScreenState();
}

class _NewHatchScreenState extends ConsumerState<NewHatchScreen> {
  final _supplier = TextEditingController();
  final _count = TextEditingController();
  final _price = TextEditingController();

  HatchSpecies _species = HatchSpecies.chicken;
  bool _own = false;
  String? _sourceBatchId;
  DateTime _setDate = dateOnly(DateTime.now());
  String _method = hatchMethods.first;
  bool _saving = false;

  @override
  void dispose() {
    _supplier.dispose();
    _count.dispose();
    _price.dispose();
    super.dispose();
  }

  bool get _isDuck => _species == HatchSpecies.duck || _species == HatchSpecies.muscovy;

  Future<void> _save(List<BatchStats> eggBatches) async {
    final count = parseBnInt(_count.text) ?? 0;
    if (count <= 0) return showToast(context, 'ডিমের সংখ্যা লিখুন');
    if (_own) {
      final src = eggBatches.where((s) => s.batch.id == _sourceBatchId).firstOrNull;
      if (src == null) return showToast(context, 'কোন ব্যাচের ডিম, বাছাই করুন');
      if (count > src.eggStock) {
        return showToast(context, '${src.batch.name}-এ স্টকে আছে ${bnDigits(src.eggStock)}টি ডিম');
      }
    }
    setState(() => _saving = true);
    final repo = ref.read(hatchRepoProvider);
    final hatch = HatchBatch(
      id: newId(),
      name: await repo.nextName(),
      species: _species,
      incubationDays: _species.days,
      ownEggs: _own,
      sourceBatchId: _own ? _sourceBatchId : null,
      supplier: _own ? null : _supplier.text,
      eggCount: count,
      eggPrice: _own ? null : parseBnNum(_price.text),
      setDate: _setDate,
      method: _method,
      candle1Day: _species.candle1Day,
      candle2Day: _species.candle2Day,
    );
    await repo.create(hatch);
    await ref.read(reminderServiceProvider).requestPermission();
    if (!mounted) return;
    showToast(context, '${hatch.name}: ${bnDigits(count)}টি ডিম বসানো হয়েছে');
    context.pushReplacement(Routes.hatch(hatch.id));
  }

  @override
  Widget build(BuildContext context) {
    final stats = ref.watch(allBatchStatsProvider).valueOrNull ?? const <BatchStats>[];
    final eggBatches = stats.where((s) => s.batch.isActive && s.batch.birdType.eggs).toList();
    final batches = [for (final s in eggBatches) s.batch];
    final source = eggBatches.where((s) => s.batch.id == _sourceBatchId).firstOrNull;

    final count = parseBnInt(_count.text) ?? 0;
    final price = parseBnNum(_price.text) ?? 0;
    final cost = count * price;
    final c1 = _setDate.add(Duration(days: _species.candle1Day));
    final c2 = _setDate.add(Duration(days: _species.candle2Day));
    final hatchDay = _setDate.add(Duration(days: _species.days));
    final today = dateOnly(DateTime.now());

    Widget speciesCard(HatchSpecies s) {
      final selected = s == _species || (s == HatchSpecies.duck && _isDuck);
      return Expanded(
        child: KCard(
          style: selected ? CardStyle.selected : CardStyle.normal,
          padding: const EdgeInsets.all(10),
          onTap: () => setState(() => _species = s),
          child: Row(children: [
            Svg(s.asset, size: 52),
            const SizedBox(width: 8),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(s.label, style: AppFonts.heading(size: 20)),
                Text(s.hint, style: AppFonts.muted(size: 12)),
              ]),
            ),
          ]),
        ),
      );
    }

    return Scaffold(
      appBar: const GreenBar(
        title: 'ডিম বসানো',
        actions: [Padding(padding: EdgeInsets.only(right: 12), child: Svg('assets/svg/incubator.svg', size: 44))],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('পাখির ধরন', style: AppFonts.heading(size: 19, color: AppColors.text)),
          const SizedBox(height: 8),
          Row(children: [speciesCard(HatchSpecies.chicken), const SizedBox(width: 10), speciesCard(HatchSpecies.duck)]),
          const SizedBox(height: 10),
          Row(children: [speciesCard(HatchSpecies.quail), const SizedBox(width: 10), speciesCard(HatchSpecies.turkey)]),
          if (_isDuck) ...[
            const SizedBox(height: 8),
            InkWell(
              onTap: () => setState(
                  () => _species = _species == HatchSpecies.muscovy ? HatchSpecies.duck : HatchSpecies.muscovy),
              child: Row(children: [
                CheckBox30(checked: _species == HatchSpecies.muscovy),
                const SizedBox(width: 10),
                Expanded(child: Text('মাসকোভি হাঁস (৩৫ দিনে ফোটে)', style: AppFonts.body())),
              ]),
            ),
          ],
          const SizedBox(height: 16),
          Text('ডিমের উৎস', style: AppFonts.heading(size: 19, color: AppColors.text)),
          const SizedBox(height: 8),
          Segmented<bool>(
            options: const [true, false],
            labelOf: (o) => o ? 'নিজের ব্যাচ থেকে' : 'কিনে আনা',
            selected: _own,
            onChanged: (o) => setState(() => _own = o),
          ),
          const SizedBox(height: 12),
          KCard(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
            child: Column(children: [
              if (_own)
                FormRow(
                  icon: Icons.home_work_outlined,
                  label: 'কোন ব্যাচ',
                  child: PickerBox(
                    text: source == null
                        ? (batches.isEmpty ? 'ডিমের কোনো ব্যাচ নেই' : 'বাছাই করুন')
                        : '${source.batch.name} · স্টকে ${bnDigits(source.eggStock)}',
                    onTap: batches.isEmpty
                        ? null
                        : () async {
                            final id = await pickBatch(context, batches: batches, selectedId: _sourceBatchId);
                            if (id != null && id.isNotEmpty) setState(() => _sourceBatchId = id);
                          },
                  ),
                )
              else
                FormRow(
                  icon: Icons.person_outline,
                  label: 'কার কাছ থেকে',
                  child: KInput(controller: _supplier, hint: 'নাম / গ্রাম'),
                ),
              FormRow(
                icon: Icons.egg_outlined,
                label: 'ডিমের সংখ্যা',
                child: KInput(
                    controller: _count, number: true, decimal: false, suffix: 'পিস', onChanged: (_) => setState(() {})),
              ),
              if (!_own)
                FormRow(
                  icon: Icons.payments_outlined,
                  label: 'প্রতি পিস দাম',
                  child: KInput(controller: _price, number: true, prefix: '৳', onChanged: (_) => setState(() {})),
                ),
              FormRow(
                icon: Icons.calendar_today_outlined,
                label: 'বসানোর তারিখ',
                child: PickerBox(
                  text: isSameDay(_setDate, today) ? 'আজ, ${bnDateShort(_setDate)}' : bnDate(_setDate),
                  highlight: isSameDay(_setDate, today),
                  onTap: () async {
                    final d = await pickPastDate(context, _setDate);
                    if (d != null) setState(() => _setDate = dateOnly(d));
                  },
                ),
              ),
              FormRow(
                icon: Icons.inventory_2_outlined,
                label: 'পদ্ধতি',
                last: true,
                child: Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final m in hatchMethods)
                    Pill(m, selected: _method == m, onTap: () => setState(() => _method = m)),
                ]),
              ),
            ]),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: AppColors.redSoft, borderRadius: BorderRadius.circular(14)),
            child: Row(children: [
              const Svg('assets/svg/coins-r.svg', size: 32),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  _own
                      ? 'বাছাই করা ব্যাচের ডিমের স্টক থেকে ${bnDigits(count)}টি বাদ যাবে।'
                      : '${cost > 0 ? bnTaka(cost) : 'দাম'} "ডিম কেনা" খরচ হিসেবে যোগ হবে। '
                          'নিজের ব্যাচ বাছাই করলে সেই ব্যাচের ডিমের স্টক থেকে বাদ যাবে।',
                  style: AppFonts.body(size: 13, color: AppColors.red),
                ),
              ),
            ]),
          ),
          const SizedBox(height: 14),
          KCard(
            style: CardStyle.tinted,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const SectionHeader('সময়সূচি (নিজে থেকে হিসাব)', icon: Icons.calendar_month_outlined),
              const SizedBox(height: 8),
              _ScheduleRow(
                  icon: Icons.lightbulb_outline,
                  label: 'ক্যান্ডলিং-১ (${bnDigits(_species.candle1Day)}ম দিন)',
                  date: bnDateShort(c1)),
              const RowDivider(),
              _ScheduleRow(
                  icon: Icons.lightbulb_outline,
                  label: 'ক্যান্ডলিং-২ (${bnDigits(_species.candle2Day)}তম দিন)',
                  date: bnDateShort(c2)),
              const RowDivider(),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Row(children: [
                  const Svg('assets/svg/chick.svg', size: 36),
                  const SizedBox(width: 10),
                  Expanded(
                      child: Text('সম্ভাব্য ফোটার তারিখ', style: AppFonts.body(weight: FontWeight.w700))),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(color: AppColors.green, borderRadius: BorderRadius.circular(20)),
                    child: Text(bnDate(hatchDay, withYear: false),
                        style: AppFonts.body(size: 14, weight: FontWeight.w700, color: Colors.white)),
                  ),
                ]),
              ),
              Row(children: [
                const Icon(Icons.notifications_none, size: 18, color: AppColors.textMuted),
                const SizedBox(width: 6),
                Expanded(child: Text('এই দিনগুলোতে রিমাইন্ডার আসবে', style: AppFonts.muted(size: 13))),
              ]),
            ]),
          ),
          const SizedBox(height: 18),
          KButton(
            label: 'ডিম বসানো সেভ করুন',
            icon: Icons.save_outlined,
            onPressed: _saving ? null : () => _save(eggBatches),
          ),
        ],
      ),
    );
  }
}

class _ScheduleRow extends StatelessWidget {
  const _ScheduleRow({required this.icon, required this.label, required this.date});
  final IconData icon;
  final String label;
  final String date;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(children: [
        Sq(icon: icon, size: 36, tone: Tone.grey),
        const SizedBox(width: 10),
        Expanded(child: Text(label, style: AppFonts.body())),
        Text(date, style: AppFonts.body(weight: FontWeight.w800)),
      ]),
    );
  }
}
