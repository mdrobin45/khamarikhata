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
import 'hatch_sheets.dart';

/// "হ্যাচ বিস্তারিত" (design: HatchDetail.html).
class HatchDetailScreen extends ConsumerWidget {
  const HatchDetailScreen({super.key, required this.hatchId});
  final String hatchId;

  Future<void> _delete(BuildContext context, WidgetRef ref, HatchBatch h) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: AppColors.cream,
        title: Text('${h.name} মুছবেন?', style: AppFonts.heading(size: 22)),
        content: Text('এই হ্যাচের খরচ ও বাচ্চা বিক্রির হিসাবও মুছে যাবে।', style: AppFonts.body()),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('না')),
          TextButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('মুছুন', style: TextStyle(color: AppColors.red))),
        ],
      ),
    );
    if (ok != true) return;
    await ref.read(hatchRepoProvider).delete(h.id);
    if (context.mounted) context.pop();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(hatchStatsProvider(hatchId));
    final stats = async.valueOrNull;
    if (stats == null) {
      return Scaffold(
        appBar: const GreenBar(title: 'হ্যাচ'),
        body: Center(
          child: async.isLoading ? const CircularProgressIndicator() : const Text('হ্যাচ পাওয়া যায়নি'),
        ),
      );
    }
    final h = stats.hatch;
    final batches = ref.watch(batchesProvider).valueOrNull ?? const <Batch>[];
    final source = batches.where((b) => b.id == h.sourceBatchId).firstOrNull;
    final today = dateOnly(DateTime.now());

    return Scaffold(
      appBar: GreenBar(
        title: h.name,
        actions: [
          if (h.isDone)
            const Padding(
              padding: EdgeInsets.only(right: 4),
              child: Center(child: Tag('শেষ', icon: Icons.check)),
            ),
          PopupMenuButton<String>(
            iconColor: Colors.white,
            onSelected: (v) {
              if (v == 'cost') showHatchCostDialog(context, hatch: h);
              if (v == 'delete') _delete(context, ref, h);
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'cost', child: Text('খরচ যোগ করুন')),
              PopupMenuItem(value: 'delete', child: Text('হ্যাচ মুছুন', style: TextStyle(color: AppColors.red))),
            ],
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: [
          KCard(
            child: Row(children: [
              PicTile(h.species == HatchSpecies.chicken ? 'assets/svg/chick.svg' : h.species.asset, size: 80),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(h.species.label, style: AppFonts.heading(size: 23)),
                  Text(
                    [
                      h.ownEggs ? 'নিজের ডিম${source == null ? '' : ' (${source.name})'}' : 'কিনে আনা',
                      if (h.supplier != null) h.supplier!,
                      if (h.method != null) h.method!,
                    ].join(' · '),
                    style: AppFonts.muted(size: 13),
                  ),
                  if (!h.isDone)
                    Text(
                      '${bnDigits(h.dayOf(today))} / ${bnDigits(h.incubationDays)} দিন · ফুটবে ${bnDate(h.expectedHatch, withYear: false)}',
                      style: AppFonts.body(size: 14, weight: FontWeight.w700),
                    ),
                ]),
              ),
            ]),
          ),
          if (!h.isDone) ...[
            const SizedBox(height: 12),
            _NextStepCard(hatch: h),
          ],
          const SizedBox(height: 12),
          _ResultsCard(hatch: h),
          if (h.isDone) ...[
            const SizedBox(height: 12),
            Row(children: [
              Expanded(
                child: StatTile(label: 'নিষিক্তের হার', value: bnPercent(h.fertilityPct), valueSize: 24),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: StatTile(
                    label: 'ফোটার হার (মোট)', value: bnPercent(h.hatchPct), tone: TileTone.dark, valueSize: 24),
              ),
            ]),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(
                child: StatTile(
                    label: 'ফোটার হার (নিষিক্ত থেকে)', value: bnPercent(h.hatchOfFertilePct), valueSize: 24),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: StatTile(
                  label: 'প্রতি বাচ্চার খরচ',
                  value: stats.costPerChick == null ? '—' : bnTaka(stats.costPerChick, decimals: 1),
                  tone: TileTone.yellow,
                  valueSize: 24,
                ),
              ),
            ]),
          ],
          const SizedBox(height: 12),
          _StepsCard(hatch: h),
          if (h.isDone) ...[
            const SizedBox(height: 12),
            _ChicksCard(stats: stats, batches: batches),
          ],
          const SizedBox(height: 12),
          _CostCard(stats: stats, onAdd: () => showHatchCostDialog(context, hatch: h)),
        ],
      ),
      bottomNavigationBar: h.isDone && stats.remaining > 0
          ? FootBar(children: [
              Expanded(
                child: KButton(
                  label: 'বাচ্চা বিক্রি',
                  style: BtnStyle.outline,
                  onPressed: () => showSellChicksDialog(context, stats: stats),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: KButton(
                  label: 'নতুন ব্যাচে পাঠান',
                  onPressed: () => context.push(Routes.newBatchFromHatch(h.id)),
                ),
              ),
            ])
          : null,
    );
  }
}

class _NextStepCard extends StatelessWidget {
  const _NextStepCard({required this.hatch});
  final HatchBatch hatch;

  @override
  Widget build(BuildContext context) {
    final h = hatch;
    final today = dateOnly(DateTime.now());
    final due = h.nextStepDue!;
    final diff = due.difference(today).inDays;
    final ready = diff <= 0;
    final when = diff < 0
        ? '${bnDigits(-diff)} দিন দেরি'
        : diff == 0
            ? 'আজ'
            : diff == 1
                ? 'কাল'
                : '${bnDigits(diff)} দিন পরে';
    return KCard(
      style: ready ? CardStyle.yellow : CardStyle.tinted,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Icon(h.nextStep == HatchStep.hatch ? Icons.egg_alt_outlined : Icons.lightbulb_outline,
              color: AppColors.green, size: 28),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('পরের ধাপ: ${hatchStepLabel(h.nextStep)}', style: AppFonts.heading(size: 20)),
              Text('${bnDate(due, withYear: false)} · $when', style: AppFonts.muted(size: 13)),
            ]),
          ),
        ]),
        const SizedBox(height: 10),
        KButton(
          label: '${hatchStepLabel(h.nextStep)} লিখুন',
          small: true,
          style: ready ? BtnStyle.primary : BtnStyle.outline,
          icon: Icons.edit_outlined,
          onPressed: () => showHatchStepSheet(context, hatch: h, step: h.nextStep),
        ),
      ]),
    );
  }
}

class _ResultsCard extends StatelessWidget {
  const _ResultsCard({required this.hatch});
  final HatchBatch hatch;

  @override
  Widget build(BuildContext context) {
    final h = hatch;
    final rows = <(String, int?, Color, Color)>[
      ('ডিম বসানো', h.eggCount, const Color(0xFFE8C76A), AppColors.text),
      ('নিষিক্ত', h.fertile, AppColors.limeSoft, AppColors.text),
      ('জীবিত ভ্রূণ', h.aliveEmbryos, AppColors.lime, Colors.white),
      ('ফোটা বাচ্চা', h.hatched, AppColors.green, Colors.white),
    ];
    return KCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('ফলাফল', style: AppFonts.heading(size: 21)),
        const SizedBox(height: 10),
        for (final (label, value, color, fg) in rows)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(children: [
              SizedBox(width: 104, child: Text(label, style: AppFonts.body(size: 14))),
              Expanded(
                child: LayoutBuilder(builder: (context, c) {
                  final frac = value == null || h.eggCount == 0 ? 0.0 : value / h.eggCount;
                  return Container(
                    height: 30,
                    decoration: BoxDecoration(color: AppColors.barTrack.withValues(alpha: 0.5), borderRadius: BorderRadius.circular(8)),
                    alignment: Alignment.centerLeft,
                    child: value == null
                        ? Padding(
                            padding: const EdgeInsets.only(left: 10),
                            child: Text('—', style: AppFonts.muted(size: 14)),
                          )
                        : Container(
                            width: c.maxWidth * (frac > 1 ? 1 : frac),
                            decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(8)),
                            alignment: Alignment.centerRight,
                            padding: const EdgeInsets.only(right: 8),
                            child: Text(bnDigits(value),
                                style: AppFonts.number(size: 15, color: fg), overflow: TextOverflow.visible, softWrap: false),
                          ),
                  );
                }),
              ),
            ]),
          ),
      ]),
    );
  }
}

class _StepsCard extends StatelessWidget {
  const _StepsCard({required this.hatch});
  final HatchBatch hatch;

  @override
  Widget build(BuildContext context) {
    final h = hatch;
    final steps = <(IconData, String, String, HatchStep?, bool)>[
      (
        Icons.egg_outlined,
        'ডিম বসানো · ${bnDateShort(h.setDate)}',
        '${bnDigits(h.eggCount)} ডিম${h.eggPrice == null ? '' : ' · প্রতি পিস ${bnTaka(h.eggPrice, decimals: 1)}'}',
        null,
        true,
      ),
      (
        Icons.lightbulb_outline,
        'ক্যান্ডলিং-১ · ${bnDateShort(h.candle1Date ?? h.candle1Due)}',
        h.candle1Date == null
            ? 'বাকি'
            : 'নিষিক্ত ${bnDigits(h.fertile)} · অনিষিক্ত (বাতিল) ${bnDigits(h.infertile)}',
        HatchStep.candle1,
        h.candle1Date != null,
      ),
      (
        Icons.lightbulb_outline,
        'ক্যান্ডলিং-২ · ${bnDateShort(h.candle2Date ?? h.candle2Due)}',
        h.candle2Date == null
            ? 'বাকি'
            : 'জীবিত ভ্রূণ ${bnDigits(h.aliveEmbryos)} · মৃত ভ্রূণ ${bnDigits(h.deadEmbryo)}',
        HatchStep.candle2,
        h.candle2Date != null,
      ),
      (
        Icons.egg_alt_outlined,
        'ফোটা · ${bnDateShort(h.hatchDate ?? h.expectedHatch)}',
        h.hatchDate == null
            ? 'বাকি'
            : '${bnDigits(h.hatched)} বাচ্চা${(h.weak ?? 0) > 0 ? ' · দুর্বল/বিকলাঙ্গ ${bnDigits(h.weak)}' : ''}',
        HatchStep.hatch,
        h.hatchDate != null,
      ),
    ];

    return KCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('ধাপ', style: AppFonts.heading(size: 21)),
        const SizedBox(height: 8),
        for (var i = 0; i < steps.length; i++)
          InkWell(
            // A recorded step can be corrected by tapping it.
            onTap: steps[i].$4 != null && steps[i].$5
                ? () => showHatchStepSheet(context, hatch: h, step: steps[i].$4!)
                : null,
            child: IntrinsicHeight(
              child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Column(children: [
                  Circ(icon: steps[i].$1, tone: steps[i].$5 ? Tone.dark : Tone.grey, size: 40),
                  if (i < steps.length - 1)
                    Expanded(child: Container(width: 3, color: steps[i + 1].$5 ? AppColors.lime : AppColors.barTrack)),
                ]),
                const SizedBox(width: 12),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 4, bottom: 14),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(steps[i].$2,
                          style: AppFonts.heading(size: 18, color: steps[i].$5 ? AppColors.green : AppColors.textMuted)),
                      Text(steps[i].$3, style: AppFonts.muted(size: 13)),
                    ]),
                  ),
                ),
                if (steps[i].$4 != null && steps[i].$5)
                  const Padding(
                    padding: EdgeInsets.only(top: 8),
                    child: Icon(Icons.edit_outlined, size: 18, color: AppColors.textMuted),
                  ),
              ]),
            ),
          ),
      ]),
    );
  }
}

class _ChicksCard extends StatelessWidget {
  const _ChicksCard({required this.stats, required this.batches});
  final HatchStats stats;
  final List<Batch> batches;

  @override
  Widget build(BuildContext context) {
    final weak = stats.hatch.weak ?? 0;
    final rows = <Widget>[
      if (stats.sold > 0)
        _ChickRow(
          leading: const Svg('assets/svg/coins-g.svg', size: 40),
          title: 'বিক্রি: ${bnDigits(stats.sold)}টি',
          sub: [
            if (stats.sold > 0) 'প্রতিটি গড়ে ${bnTaka(stats.income / stats.sold, decimals: 1)}',
            'আয় ${bnTaka(stats.income)}',
          ].join(' · '),
        ),
      for (final b in stats.transfers)
        _ChickRow(
          leading: Svg(b.birdType.asset, size: 40),
          title: 'নিজের নতুন ব্যাচে: ${bnDigits(b.initialCount)}টি',
          sub: '${b.name} · বাচ্চার দাম ${bnTaka(b.chickPrice ?? 0, decimals: 1)} ধরা হয়েছে',
          onTap: () => context.push(Routes.batch(b.id)),
        ),
      if (stats.remaining > 0)
        _ChickRow(
          leading: const Sq(icon: Icons.warning_amber_rounded, tone: Tone.grey, size: 40),
          title: 'হাতে আছে: ${bnDigits(stats.remaining)}টি',
          sub: weak > 0 ? 'এর মধ্যে দুর্বল ${bnDigits(weak)}টি · কোথাও পাঠানো হয়নি' : 'কোথাও পাঠানো হয়নি',
        ),
    ];
    return KCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('বাচ্চা কোথায় গেল', style: AppFonts.heading(size: 21)),
        if (rows.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text('কোনো বাচ্চা নেই', style: AppFonts.muted()),
          ),
        for (final r in rows) ...[const RowDivider(), r],
      ]),
    );
  }
}

class _ChickRow extends StatelessWidget {
  const _ChickRow({required this.leading, required this.title, required this.sub, this.onTap});
  final Widget leading;
  final String title;
  final String sub;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(children: [
          SizedBox(width: 48, child: Center(child: leading)),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: AppFonts.heading(size: 18, color: AppColors.text)),
              Text(sub, style: AppFonts.muted(size: 13)),
            ]),
          ),
          if (onTap != null) const Icon(Icons.chevron_right, color: AppColors.text),
        ]),
      ),
    );
  }
}

class _CostCard extends StatelessWidget {
  const _CostCard({required this.stats, required this.onAdd});
  final HatchStats stats;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    // Group by category, as in the design.
    final byCat = <String, double>{};
    for (final e in stats.costs) {
      byCat[e.category.label] = (byCat[e.category.label] ?? 0) + e.amount;
    }
    return KCard(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final entry in byCat.entries) ...[
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Row(children: [
              Expanded(child: Text(entry.key, style: AppFonts.body())),
              Text(bnTaka(entry.value), style: AppFonts.body(weight: FontWeight.w700)),
            ]),
          ),
          const RowDivider(),
        ],
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(children: [
            Expanded(child: Text('মোট খরচ', style: AppFonts.heading(size: 19, color: AppColors.text))),
            Text(bnTaka(stats.totalCost), style: AppFonts.number(size: 22, color: AppColors.red)),
          ]),
        ),
        TextButton.icon(onPressed: onAdd, icon: const Icon(Icons.add), label: const Text('খরচ যোগ করুন (বিদ্যুৎ ইত্যাদি)')),
      ]),
    );
  }
}
