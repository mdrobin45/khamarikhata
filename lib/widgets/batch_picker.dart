import 'package:flutter/material.dart';

import '../app/theme.dart';
import '../data/models/models.dart';
import 'ui.dart';

/// Bottom sheet to choose a batch. [allowGeneral] adds a "সাধারণ খামার খরচ"
/// option, returned as an empty string.
Future<String?> pickBatch(
  BuildContext context, {
  required List<Batch> batches,
  String? selectedId,
  bool allowGeneral = false,
}) {
  return showModalBottomSheet<String>(
    context: context,
    backgroundColor: AppColors.cream,
    showDragHandle: true,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    builder: (c) => SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(c).size.height * 0.7),
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          children: [
            Text('ব্যাচ বাছাই করুন', style: AppFonts.heading(size: 24, weight: FontWeight.w800)),
            const SizedBox(height: 10),
            if (allowGeneral)
              _Option(
                leading: const Sq(icon: Icons.home_work_outlined, tone: Tone.grey),
                title: 'সাধারণ খামার খরচ',
                sub: 'কোনো ব্যাচের সাথে যুক্ত নয়',
                selected: selectedId == null || selectedId.isEmpty,
                onTap: () => Navigator.pop(c, ''),
              ),
            for (final b in batches.where((b) => b.isActive))
              _Option(
                leading: PicTile(b.birdType.asset, size: 48),
                title: b.name,
                sub: [b.birdType.shortLabel, if (b.shed != null) b.shed!].join(' · '),
                selected: b.id == selectedId,
                onTap: () => Navigator.pop(c, b.id),
              ),
          ],
        ),
      ),
    ),
  );
}

class _Option extends StatelessWidget {
  const _Option({
    required this.leading,
    required this.title,
    required this.sub,
    required this.selected,
    required this.onTap,
  });
  final Widget leading;
  final String title;
  final String sub;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: KCard(
        style: selected ? CardStyle.selected : CardStyle.normal,
        padding: const EdgeInsets.all(10),
        onTap: onTap,
        child: Row(children: [
          leading,
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: AppFonts.heading(size: 19, color: AppColors.text)),
              Text(sub, style: AppFonts.muted(size: 13)),
            ]),
          ),
          Radio28(checked: selected),
        ]),
      ),
    );
  }
}

/// Date picker limited to the past (records can't be in the future).
Future<DateTime?> pickPastDate(BuildContext context, DateTime initial, {DateTime? first}) {
  final now = DateTime.now();
  return showDatePicker(
    context: context,
    initialDate: initial.isAfter(now) ? now : initial,
    firstDate: first ?? DateTime(now.year - 3),
    lastDate: now,
    locale: const Locale('bn', 'BD'),
  );
}
