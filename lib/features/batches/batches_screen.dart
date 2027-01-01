import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/bn.dart';
import '../../core/domain.dart';
import '../../state/providers.dart';
import '../../widgets/ui.dart';
import 'batch_card.dart';

/// Batch list with active/closed tabs and a type filter (design: Batches.html).
class BatchesScreen extends ConsumerStatefulWidget {
  const BatchesScreen({super.key});

  @override
  ConsumerState<BatchesScreen> createState() => _BatchesScreenState();
}

class _BatchesScreenState extends ConsumerState<BatchesScreen> {
  bool _closed = false;
  BirdType? _type;

  @override
  Widget build(BuildContext context) {
    final all = ref.watch(allBatchStatsProvider).valueOrNull ?? const [];
    final activeCount = all.where((s) => s.batch.isActive).length;
    final closedCount = all.length - activeCount;
    final types = {for (final s in all) s.batch.birdType}.toList()
      ..sort((a, b) => a.index.compareTo(b.index));
    final list = all
        .where((s) => s.batch.isActive != _closed)
        .where((s) => _type == null || s.batch.birdType == _type)
        .toList();

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            Row(children: [
              const SizedBox(width: 48),
              Expanded(
                child: Text('আমার ব্যাচ',
                    textAlign: TextAlign.center,
                    style: AppFonts.heading(size: 30, weight: FontWeight.w800)),
              ),
              IconButton(
                icon: const Icon(Icons.search, color: AppColors.green, size: 28),
                onPressed: () => showToast(context, 'খোঁজার সুবিধা শীঘ্রই আসছে'),
              ),
            ]),
            const SizedBox(height: 8),
            Segmented<bool>(
              options: const [false, true],
              labelOf: (c) => c ? 'বন্ধ (${bnDigits(closedCount)})' : 'চলমান (${bnDigits(activeCount)})',
              selected: _closed,
              onChanged: (v) => setState(() => _closed = v),
            ),
            if (types.length > 1) ...[
              const SizedBox(height: 12),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(children: [
                  Pill('সব', selected: _type == null, onTap: () => setState(() => _type = null)),
                  for (final t in types) ...[
                    const SizedBox(width: 8),
                    Pill(t.shortLabel, selected: _type == t, onTap: () => setState(() => _type = t)),
                  ],
                ]),
              ),
            ],
            const SizedBox(height: 14),
            if (list.isEmpty)
              EmptyState(
                asset: 'assets/svg/barn.svg',
                title: _closed ? 'কোনো বন্ধ ব্যাচ নেই' : 'কোনো চলমান ব্যাচ নেই',
              )
            else
              for (final s in list) ...[
                BatchListCard(stats: s, onTap: () => context.push(Routes.batch(s.batch.id))),
                const SizedBox(height: 12),
              ],
            _NewBatchButton(onTap: () => context.push(Routes.newBatch)),
          ],
        ),
      ),
    );
  }
}

class _NewBatchButton extends StatelessWidget {
  const _NewBatchButton({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(18);
    return Material(
      color: AppColors.paper,
      borderRadius: radius,
      child: InkWell(
        borderRadius: radius,
        onTap: onTap,
        child: Container(
          height: 60,
          decoration: BoxDecoration(
            borderRadius: radius,
            border: Border.all(color: AppColors.green, width: 2),
          ),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            const Icon(Icons.add, color: AppColors.green, size: 26),
            const SizedBox(width: 8),
            Flexible(child: Text('নতুন ব্যাচ খুলুন', style: AppFonts.heading(size: 20))),
          ]),
        ),
      ),
    );
  }
}
