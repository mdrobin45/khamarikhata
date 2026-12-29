import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/bn.dart';
import '../../core/calc.dart';
import '../../data/models/models.dart';
import '../../state/providers.dart';
import '../../widgets/ui.dart';

/// "হ্যাচারি" (design: HatchList.html).
class HatchListScreen extends ConsumerStatefulWidget {
  const HatchListScreen({super.key});

  @override
  ConsumerState<HatchListScreen> createState() => _HatchListScreenState();
}

class _HatchListScreenState extends ConsumerState<HatchListScreen> {
  bool _showDone = false;

  @override
  Widget build(BuildContext context) {
    final all = ref.watch(allHatchStatsProvider).valueOrNull ?? const <HatchStats>[];
    final running = all.where((s) => !s.hatch.isDone).toList()
      ..sort((a, b) => (a.hatch.nextStepDue ?? a.hatch.expectedHatch).compareTo(b.hatch.nextStepDue ?? b.hatch.expectedHatch));
    final done = all.where((s) => s.hatch.isDone).toList()
      ..sort((a, b) => b.hatch.hatchDate!.compareTo(a.hatch.hatchDate!));
    final inMachine = running.fold<int>(0, (s, h) => s + h.hatch.eggsInIncubator);
    final last = done.firstOrNull;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppColors.cream,
        foregroundColor: AppColors.green,
        centerTitle: true,
        toolbarHeight: 64,
        title: Text('হ্যাচারি', style: AppFonts.heading(size: 28, weight: FontWeight.w800)),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: AppColors.green, borderRadius: BorderRadius.circular(22)),
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('ডিম ফোটানোর হিসাব', style: AppFonts.heading(size: 23, color: Colors.white)),
                  const SizedBox(height: 2),
                  Text('ক্যান্ডলিং থেকে ফোটা পর্যন্ত সব ধাপ',
                      style: AppFonts.body(size: 13, color: const Color(0xFFD7EBC8))),
                  const SizedBox(height: 12),
                  KButton(
                    label: 'ডিম বসান',
                    style: BtnStyle.light,
                    small: true,
                    icon: Icons.add,
                    onPressed: () => context.push(Routes.newHatch),
                  ),
                ]),
              ),
              const SizedBox(width: 8),
              Container(
                width: 110,
                height: 110,
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18)),
                alignment: Alignment.center,
                child: const Svg('assets/svg/incubator.svg', size: 92),
              ),
            ]),
          ),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
              child: StatTile(
                  label: 'মেশিনে ডিম', value: bnNum(inMachine), tone: TileTone.yellow, valueSize: 22),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: StatTile(
                  label: 'শেষ ফোটার হার',
                  value: last?.hatch.hatchPct == null ? '—' : bnPercent(last!.hatch.hatchPct),
                  valueSize: 22),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: StatTile(
                  label: 'প্রতি বাচ্চা খরচ',
                  value: last?.costPerChick == null ? '—' : bnTaka(last!.costPerChick, decimals: 1),
                  tone: TileTone.white,
                  valueSize: 22),
            ),
          ]),
          const SizedBox(height: 12),
          Segmented<bool>(
            options: const [false, true],
            labelOf: (d) => d ? 'শেষ (${bnDigits(done.length)})' : 'চলমান (${bnDigits(running.length)})',
            selected: _showDone,
            onChanged: (d) => setState(() => _showDone = d),
          ),
          const SizedBox(height: 12),
          if (!_showDone) ...[
            if (running.isEmpty)
              const EmptyState(
                asset: 'assets/svg/eggs.svg',
                title: 'মেশিনে কোনো ডিম নেই',
                message: 'ডিম বসালে ক্যান্ডলিং ও ফোটার তারিখ নিজে থেকে হিসাব হবে',
              ),
            for (final s in running) ...[
              _RunningCard(hatch: s.hatch),
              const SizedBox(height: 10),
            ],
            if (last != null) ...[
              const SizedBox(height: 6),
              Text('সর্বশেষ শেষ হয়েছে', style: AppFonts.heading(size: 20, weight: FontWeight.w800)),
              const SizedBox(height: 8),
              _DoneRow(stats: last),
            ],
          ] else ...[
            if (done.isEmpty)
              const EmptyState(asset: 'assets/svg/chick.svg', title: 'এখনো কোনো হ্যাচ শেষ হয়নি'),
            for (final s in done) ...[
              _DoneRow(stats: s),
              const SizedBox(height: 10),
            ],
          ],
        ],
      ),
    );
  }
}

class _RunningCard extends StatelessWidget {
  const _RunningCard({required this.hatch});
  final HatchBatch hatch;

  @override
  Widget build(BuildContext context) {
    final h = hatch;
    final today = dateOnly(DateTime.now());
    final due = h.nextStepDue!;
    final diff = due.difference(today).inDays;
    final label = hatchStepLabel(h.nextStep);
    final (String tagText, Tone tagTone) = diff < 0
        ? ('$label দেরি', Tone.red)
        : diff == 0
            ? ('আজ $label', Tone.yellow)
            : diff == 1
                ? ('কাল $label', Tone.grey)
                : ('${bnDigits(diff)} দিন পর $label', Tone.grey);
    final day = h.dayOf(today);
    final progress = h.incubationDays == 0 ? 0.0 : (day / h.incubationDays).clamp(0, 1).toDouble();
    final source = h.ownEggs ? 'নিজের ডিম' : 'কিনে আনা';

    return KCard(
      style: diff <= 0 ? CardStyle.yellow : CardStyle.normal,
      padding: const EdgeInsets.all(14),
      onTap: () => context.push(Routes.hatch(h.id)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(color: AppColors.yellowSoft, borderRadius: BorderRadius.circular(14)),
            alignment: Alignment.center,
            child: const Svg('assets/svg/eggs.svg', size: 50),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: Text(h.name, style: AppFonts.heading(size: 22))),
                Tag(tagText, tone: tagTone),
              ]),
              Text(
                [h.species.label, '${bnDigits(h.eggCount)} ডিম', source, if (h.method != null) h.method!].join(' · '),
                style: AppFonts.muted(size: 13),
              ),
            ]),
          ),
        ]),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(child: ProgressBar5(progress)),
          const SizedBox(width: 10),
          Text('${bnDigits(day < 0 ? 0 : day)} / ${bnDigits(h.incubationDays)} দিন',
              style: AppFonts.body(size: 14, weight: FontWeight.w700)),
        ]),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 6, children: [
          Tag('ফুটবে ${bnDate(h.expectedHatch, withYear: false)}', icon: Icons.calendar_today_outlined),
          if (h.fertile != null) Tag('নিষিক্ত ${bnDigits(h.fertile)} (${bnPercent(h.fertilityPct, decimals: 0)})'),
          if (h.infertile != null && h.infertile! > 0) Tag('অনিষিক্ত ${bnDigits(h.infertile)}', tone: Tone.red),
          if (h.deadEmbryo != null && h.deadEmbryo! > 0) Tag('মৃত ভ্রূণ ${bnDigits(h.deadEmbryo)}', tone: Tone.red),
        ]),
      ]),
    );
  }
}

class _DoneRow extends StatelessWidget {
  const _DoneRow({required this.stats});
  final HatchStats stats;

  @override
  Widget build(BuildContext context) {
    final h = stats.hatch;
    return KCard(
      padding: const EdgeInsets.all(12),
      onTap: () => context.push(Routes.hatch(h.id)),
      child: Row(children: [
        PicTile(h.species == HatchSpecies.chicken ? 'assets/svg/chick.svg' : h.species.asset, size: 56),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(h.name, style: AppFonts.heading(size: 20)),
            Text(
              '${bnDigits(h.eggCount)} ডিম → ${bnDigits(h.hatched ?? 0)} বাচ্চা · ${bnDateShort(h.hatchDate!)}',
              style: AppFonts.muted(size: 13),
            ),
            if (stats.remaining > 0)
              Text('হাতে ${bnDigits(stats.remaining)}টি বাচ্চা', style: AppFonts.body(size: 13, color: AppColors.red)),
          ]),
        ),
        Tag(bnPercent(h.hatchPct)),
        const Icon(Icons.chevron_right, color: AppColors.text),
      ]),
    );
  }
}
