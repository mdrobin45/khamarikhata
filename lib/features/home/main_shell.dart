import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../state/providers.dart';
import '../../widgets/ui.dart';

/// Holds the four tabs and the bottom bar with the centre ➕ button
/// (design: .nav / .fab).
class MainShell extends ConsumerWidget {
  const MainShell({super.key, required this.shell});
  final StatefulNavigationShell shell;

  void _go(int i) => shell.goBranch(i, initialLocation: i == shell.currentIndex);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hatchery = ref.watch(farmProvider).valueOrNull?.hasHatchery ?? false;
    return Scaffold(
      body: shell,
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: AppColors.paper,
          border: Border(top: BorderSide(color: Color(0xFFE6E9DD), width: 1.5)),
        ),
        child: SafeArea(
          top: false,
          // Each tab takes an equal share of the width, so the highlight
          // never runs into its neighbour or the ➕ on narrow phones.
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
            child: Row(
              children: [
                _NavItem(icon: Icons.home_outlined, label: 'হোম', on: shell.currentIndex == 0, onTap: () => _go(0)),
                _NavItem(icon: Icons.flutter_dash, label: 'ব্যাচ', on: shell.currentIndex == 1, onTap: () => _go(1)),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: _Fab(onTap: () => showQuickAdd(context, hatchery: hatchery)),
                ),
                _NavItem(icon: Icons.bar_chart, label: 'হিসাব', on: shell.currentIndex == 2, onTap: () => _go(2)),
                _NavItem(icon: Icons.more_horiz, label: 'আরও', on: shell.currentIndex == 3, onTap: () => _go(3)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({required this.icon, required this.label, required this.on, required this.onTap});
  final IconData icon;
  final String label;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(16);
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 3),
        child: Material(
          color: on ? AppColors.greenTag : Colors.transparent,
          borderRadius: radius,
          child: InkWell(
            borderRadius: radius,
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 2),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, size: 26, color: AppColors.green),
                  const SizedBox(height: 2),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(label,
                        maxLines: 1,
                        style: AppFonts.body(
                            size: 13,
                            weight: on ? FontWeight.w700 : FontWeight.w500,
                            color: AppColors.green,
                            height: 1.1)),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Fab extends StatelessWidget {
  const _Fab({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.green,
      shape: const CircleBorder(),
      elevation: 6,
      shadowColor: const Color(0x59155E2C),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: const SizedBox(
          width: 60,
          height: 60,
          child: Icon(Icons.add, color: Colors.white, size: 34),
        ),
      ),
    );
  }
}

/// "দ্রুত এন্ট্রি" bottom sheet (design: QuickAdd.html).
Future<void> showQuickAdd(BuildContext context, {bool hatchery = false}) {
  final router = GoRouter.of(context);
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: AppColors.cream,
    barrierColor: const Color(0x8C0E1E12),
    showDragHandle: true,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    builder: (sheetContext) {
      void open(String route) {
        Navigator.of(sheetContext).pop();
        router.push(route);
      }

      Widget option(IconData icon, Tone tone, String title, String sub, String route) => Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: KCard(
              padding: const EdgeInsets.all(14),
              onTap: () => open(route),
              child: Row(children: [
                Circ(icon: icon, tone: tone),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(title, style: AppFonts.heading(size: 18, color: AppColors.text)),
                    Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppFonts.muted(size: 13)),
                  ]),
                ),
                const Icon(Icons.chevron_right, color: AppColors.textSub),
              ]),
            ),
          );

      return SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('কী লিখবেন?', style: AppFonts.heading(size: 22, weight: FontWeight.w800)),
              const SizedBox(height: 12),
              option(Icons.edit_note, Tone.green, 'দৈনিক এন্ট্রি', 'মৃত্যু, খাবার, ডিম', Routes.daily()),
              option(Icons.payments_outlined, Tone.red, 'খরচ', 'খাবার, ঔষধ, বেতন…', Routes.expense()),
              option(Icons.sell_outlined, Tone.green, 'বিক্রি / আয়', 'মুরগি, ডিম, বাচ্চা…', Routes.income()),
              option(Icons.vaccines_outlined, Tone.yellow, 'ভ্যাকসিন দিলাম', 'আজকের ভ্যাকসিন চিহ্ন দিন',
                  Routes.vaccines()),
              if (hatchery)
                option(Icons.egg_alt_outlined, Tone.yellow, 'ডিম বসান', 'হ্যাচারিতে নতুন হ্যাচ', Routes.newHatch),
              const SizedBox(height: 4),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                const Icon(Icons.info_outline, size: 18, color: AppColors.textMuted),
                const SizedBox(width: 6),
                Flexible(child: Text('ব্যাচ পরের স্ক্রিনে বাছাই করবেন', style: AppFonts.muted(size: 13))),
              ]),
            ],
          ),
        ),
      );
    },
  );
}
