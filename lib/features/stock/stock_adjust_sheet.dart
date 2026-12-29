import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../core/bn.dart';
import '../../core/domain.dart';
import '../../data/models/models.dart';
import '../../data/repositories/repositories.dart';
import '../../state/providers.dart';
import '../../widgets/batch_picker.dart';
import '../../widgets/ui.dart';

/// "সমন্বয়": own use, damage, or a correction after counting the stock.
Future<void> showStockAdjustSheet(
  BuildContext context, {
  required StockKind kind,
  String? batchId,
  required double currentStock,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: AppColors.cream,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    builder: (_) => _AdjustSheet(kind: kind, batchId: batchId, currentStock: currentStock),
  );
}

class _AdjustSheet extends ConsumerStatefulWidget {
  const _AdjustSheet({required this.kind, this.batchId, required this.currentStock});
  final StockKind kind;
  final String? batchId;
  final double currentStock;

  @override
  ConsumerState<_AdjustSheet> createState() => _AdjustSheetState();
}

class _AdjustSheetState extends ConsumerState<_AdjustSheet> {
  final _qty = TextEditingController();
  final _notes = TextEditingController();
  late StockReason _reason = widget.kind == StockKind.egg ? StockReason.ownUse : StockReason.adjust;
  late String? _batchId = widget.batchId;
  String? _feedType;
  DateTime _date = dateOnly(DateTime.now());

  /// For "সমন্বয়": the counted stock replaces the computed one.
  bool get _isCount => _reason == StockReason.adjust;
  bool get _egg => widget.kind == StockKind.egg;

  @override
  void dispose() {
    _qty.dispose();
    _notes.dispose();
    super.dispose();
  }

  /// Feed quantities are typed in bags and stored in kg.
  double _toStored(double typed) => _egg ? typed : typed * ref.read(sessionProvider).bagKg;

  double? get _change {
    final typed = parseBnNum(_qty.text);
    if (typed == null) return null;
    final v = _toStored(typed);
    return _isCount ? v - _currentForType : -v;
  }

  /// Batch the egg correction applies to (null = whole farm / general).
  String? get _eggBatch => (_batchId?.isEmpty ?? true) ? null : _batchId;

  /// Stock the app currently computes for the chosen batch or feed type.
  double get _currentForType {
    if (_egg) {
      final s = ref.read(eggStockSummaryProvider(_eggBatch)).valueOrNull;
      return s?.stock.toDouble() ?? widget.currentStock;
    }
    final s = ref.read(feedStockSummaryProvider).valueOrNull;
    if (s == null) return widget.currentStock;
    if (_feedType == null) return s.stockKg;
    return s.types.where((t) => t.type == _feedType).firstOrNull?.stockKg ?? 0;
  }

  Future<void> _save() async {
    final change = _change;
    if (change == null) return showToast(context, 'সংখ্যা লিখুন');
    if (change == 0) return Navigator.pop(context);
    await ref.read(stockRepoProvider).save(StockMove(
          id: newId(),
          kind: widget.kind,
          date: _date,
          quantity: _egg ? change.roundToDouble() : change,
          reason: _reason,
          batchId: _egg ? _eggBatch : null,
          feedType: _egg ? null : _feedType,
          notes: _notes.text,
        ));
    if (!mounted) return;
    Navigator.pop(context);
    showToast(context, 'স্টক আপডেট হয়েছে');
  }

  String _fmt(double v) => _egg ? '${bnNum(v.round())} পিস' : '${bnNum(v / ref.read(sessionProvider).bagKg, decimals: 1)} বস্তা';

  @override
  Widget build(BuildContext context) {
    // Keep the stock figures loaded for _currentForType.
    if (_egg) {
      ref.watch(eggStockSummaryProvider(_eggBatch));
    } else {
      ref.watch(feedStockSummaryProvider);
    }
    final batches = (ref.watch(batchesProvider).valueOrNull ?? const <Batch>[])
        .where((b) => b.isActive && b.birdType.eggs)
        .toList();
    final batchName = batches.where((b) => b.id == _batchId).firstOrNull?.name;
    final change = _change;

    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, MediaQuery.viewInsetsOf(context).bottom + 16),
      child: SingleChildScrollView(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          Text(_egg ? 'ডিমের স্টক সমন্বয়' : 'খাবারের স্টক সমন্বয়', style: AppFonts.heading(size: 24)),
          const SizedBox(height: 12),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final r in StockReason.values)
              if (_egg || r != StockReason.ownUse)
                Pill(r == StockReason.adjust ? 'গুনে মিলানো' : r.label,
                    selected: _reason == r, onTap: () => setState(() => _reason = r)),
          ]),
          const SizedBox(height: 12),
          if (_egg && batches.isNotEmpty) ...[
            Field(
              label: 'ব্যাচ',
              child: PickerBox(
                text: batchName ?? 'সব / সাধারণ',
                onTap: () async {
                  final id = await pickBatch(context, batches: batches, selectedId: _batchId, allowGeneral: true);
                  if (id != null) setState(() => _batchId = id);
                },
              ),
            ),
            const SizedBox(height: 12),
          ],
          if (!_egg) ...[
            Text('খাবারের ধরন', style: AppFonts.body(weight: FontWeight.w700, color: AppColors.textLabel)),
            const SizedBox(height: 6),
            Wrap(spacing: 6, runSpacing: 6, children: [
              for (final t in feedTypes)
                Pill(t,
                    small: true,
                    selected: _feedType == t,
                    onTap: () => setState(() => _feedType = _feedType == t ? null : t)),
            ]),
            const SizedBox(height: 12),
          ],
          Field(
            label: _isCount ? 'গুনে এখন আছে' : (_reason == StockReason.ownUse ? 'কতটি নিলেন' : 'কতটি নষ্ট'),
            helper: _isCount ? 'অ্যাপের হিসাবে আছে ${_fmt(_currentForType)}' : null,
            child: KInput(
              controller: _qty,
              number: true,
              decimal: !_egg,
              suffix: _egg ? 'পিস' : 'বস্তা',
              autofocus: true,
              onChanged: (_) => setState(() {}),
            ),
          ),
          const SizedBox(height: 12),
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
          const SizedBox(height: 12),
          Field(label: 'নোট', child: KInput(controller: _notes)),
          if (change != null && change != 0) ...[
            const SizedBox(height: 12),
            KCard(
              style: change < 0 ? CardStyle.red : CardStyle.tinted,
              padding: const EdgeInsets.all(12),
              child: Text(
                'স্টক ${change < 0 ? 'কমবে' : 'বাড়বে'} ${_fmt(change.abs())}',
                style: AppFonts.body(weight: FontWeight.w700, color: change < 0 ? AppColors.red : AppColors.green),
              ),
            ),
          ],
          const SizedBox(height: 16),
          KButton(label: 'সেভ করুন', icon: Icons.check, onPressed: _save),
        ]),
      ),
    );
  }
}
