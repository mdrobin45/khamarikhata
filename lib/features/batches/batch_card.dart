import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../core/bn.dart';
import '../../core/calc.dart';
import '../../widgets/ui.dart';

Tone toneOf(String name) => switch (name) {
      'yellow' => Tone.yellow,
      'red' => Tone.red,
      'blue' => Tone.blue,
      'grey' => Tone.grey,
      _ => Tone.green,
    };

/// Compact card for the home screen's "চলমান ব্যাচ" list.
class HomeBatchCard extends StatelessWidget {
  const HomeBatchCard({super.key, required this.stats, required this.onTap});
  final BatchStats stats;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final b = stats.batch;
    final tag = b.isContract ? (text: 'চুক্তি', tone: 'blue') : batchStatusTag(stats);
    final age = b.ageDays();
    final aliveText = stats.birdsSold > 0
        ? 'জীবিত ${bnNum(stats.alive)} · ${bnNum(stats.birdsSold)} বিক্রি'
        : 'জীবিত ${bnNum(stats.alive)} / ${bnNum(stats.startingBirds)}';
    return KCard(
      padding: const EdgeInsets.all(12),
      onTap: onTap,
      child: Row(children: [
        PicTile(b.birdType.asset, size: 80),
        Container(
            width: 1.5, height: 80, color: const Color(0xFFD3DBC8), margin: const EdgeInsets.symmetric(horizontal: 12)),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(
                child: Text(b.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppFonts.heading(size: 20, color: AppColors.green)),
              ),
              Tag(tag.text, tone: toneOf(tag.tone)),
            ]),
            const SizedBox(height: 4),
            Row(children: [
              const Icon(Icons.calendar_today_outlined, size: 18, color: AppColors.textSub),
              const SizedBox(width: 6),
              Expanded(child: Text(bnAge(age), style: AppFonts.body(size: 15))),
            ]),
            const SizedBox(height: 2),
            Row(children: [
              const Icon(Icons.flutter_dash, size: 18, color: AppColors.textSub),
              const SizedBox(width: 6),
              Expanded(
                child: Text(aliveText,
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: AppFonts.body(size: 15)),
              ),
            ]),
            const SizedBox(height: 8),
            Row(children: [
              Expanded(child: ProgressBar5(stats.survivalPct / 100)),
              const SizedBox(width: 8),
              Text(bnPercent(stats.survivalPct),
                  style: AppFonts.body(size: 14, weight: FontWeight.w700)),
            ]),
          ]),
        ),
      ]),
    );
  }
}

/// Larger card for the batch list (design: Batches.html).
class BatchListCard extends StatelessWidget {
  const BatchListCard({super.key, required this.stats, required this.onTap});
  final BatchStats stats;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final b = stats.batch;
    final tag = batchStatusTag(stats);
    final subtitle = [
      if (b.breed != null) b.breed!,
      'শুরু ${bnDate(b.startDate, withYear: false)}',
      bnAge(b.ageDays()),
    ].join(' · ');

    final (String moneyLabel, double moneyValue, bool signed) = b.isContract && stats.income == 0
        ? ('নিজের খরচ', stats.ownCost, false)
        : (stats.profit >= 0 ? 'লাভ' : 'লাভ / লোকসান', stats.profit, true);

    final moneyColor = !signed
        ? AppColors.text
        : (moneyValue >= 0 ? AppColors.green : AppColors.red);

    return KCard(
      padding: const EdgeInsets.all(14),
      onTap: onTap,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          PicTile(b.birdType.asset, size: 76),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: Text(b.name, style: AppFonts.heading(size: 21))),
                const Icon(Icons.chevron_right, color: AppColors.text),
              ]),
              Text(subtitle, style: AppFonts.muted(size: 13)),
              const SizedBox(height: 6),
              Wrap(spacing: 6, runSpacing: 6, children: [
                if (b.shed != null) Tag(b.shed!, tone: Tone.grey),
                Tag(
                  b.isContract
                      ? 'চুক্তি${b.companyName != null ? ': ${b.companyName}' : ''}'
                      : 'নিজের',
                  tone: b.isContract ? Tone.blue : Tone.green,
                ),
                Tag(tag.text, tone: toneOf(tag.tone)),
              ]),
            ]),
          ),
        ]),
        const SizedBox(height: 10),
        Row(children: [
          const Icon(Icons.flutter_dash, size: 18, color: AppColors.text),
          const SizedBox(width: 6),
          Text.rich(TextSpan(children: [
            const TextSpan(text: 'জীবিত '),
            TextSpan(text: bnNum(stats.alive), style: const TextStyle(fontWeight: FontWeight.w700)),
            TextSpan(text: ' / ${bnNum(stats.startingBirds)}'),
          ]), style: AppFonts.body(size: 15)),
          const SizedBox(width: 10),
          Expanded(child: ProgressBar5(stats.survivalPct / 100)),
        ]),
        const SizedBox(height: 10),
        const _DashedDivider(),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(child: Text(moneyLabel, style: AppFonts.body(size: 15, color: AppColors.textSub))),
          Text(bnTaka(moneyValue, signed: signed), style: AppFonts.number(size: 24, color: moneyColor)),
        ]),
      ]),
    );
  }
}

class _DashedDivider extends StatelessWidget {
  const _DashedDivider();

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final count = (c.maxWidth / 8).floor();
      return Row(
        children: List.generate(
          count,
          (i) => Expanded(
            child: Container(
              height: 1.5,
              color: i.isEven ? const Color(0xFFD9DECF) : Colors.transparent,
            ),
          ),
        ),
      );
    });
  }
}
