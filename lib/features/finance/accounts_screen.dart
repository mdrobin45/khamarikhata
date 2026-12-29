import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/bn.dart';
import '../../core/domain.dart';
import '../../data/models/models.dart';
import '../../state/providers.dart';
import '../../widgets/ui.dart';

/// One row in the combined ledger.
class LedgerEntry {
  LedgerEntry.expense(Expense e, String? batchName)
      : id = e.id,
        isIncome = false,
        date = e.date,
        amount = e.amount,
        title = _expenseTitle(e),
        subtitle = [
          batchName ?? 'সাধারণ খামার খরচ',
          if (e.isCompanySupplied)
            'কোম্পানি দিয়েছে'
          else if (e.isInternalTransfer)
            'নিজের হ্যাচারি থেকে'
          else
            e.paymentMethod.label,
        ].join(' · '),
        icon = e.category.icon,
        isDue = e.paymentMethod == PaymentMethod.due,
        // Shown muted and left out of totals: no new money was spent.
        companySupplied = e.isCompanySupplied || e.isInternalTransfer,
        batchId = e.batchId,
        createdAt = e.createdAt ?? 0;

  LedgerEntry.income(Income i, String? batchName)
      : id = i.id,
        isIncome = true,
        date = i.date,
        amount = i.amount,
        title = _incomeTitle(i),
        subtitle = [
          batchName ?? 'সাধারণ',
          if (i.weightKg != null && i.rate != null)
            '${bnNum(i.weightKg)} কেজি × ${bnTaka(i.rate)}',
          i.paymentMethod.label,
        ].join(' · '),
        icon = i.category.icon,
        isDue = i.paymentMethod == PaymentMethod.due,
        companySupplied = false,
        batchId = i.batchId,
        createdAt = i.createdAt ?? 0;

  final String id;
  final bool isIncome;
  final DateTime date;
  final double amount;
  final String title;
  final String subtitle;
  final IconData icon;
  final bool isDue;
  final bool companySupplied;
  final String? batchId;
  final int createdAt;

  static String _expenseTitle(Expense e) {
    if (e.category == ExpenseCategory.feed && e.quantity != null) {
      return '${e.category.label} · ${bnNum(e.quantity)} ${e.unit ?? ''}'.trim();
    }
    return e.category.label;
  }

  static String _incomeTitle(Income i) {
    final label = i.category == IncomeCategory.birds ? 'মুরগি বিক্রি' : '${i.category.label} বিক্রি';
    if (i.category == IncomeCategory.companyPayment || i.category == IncomeCategory.companyPickup) {
      return i.category.label;
    }
    if (i.quantity != null && i.unit != null) return '$label · ${bnNum(i.quantity)} ${i.unit}';
    if (i.birdCount != null) return '$label · ${bnNum(i.birdCount)}টি';
    return label;
  }
}

enum _Kind { all, expense, income }

/// "হিসাব" tab: totals and a combined list of income and expenses
/// (design: Accounts.html).
class AccountsScreen extends ConsumerStatefulWidget {
  const AccountsScreen({super.key});

  @override
  ConsumerState<AccountsScreen> createState() => _AccountsScreenState();
}

class _AccountsScreenState extends ConsumerState<AccountsScreen> {
  _Kind _kind = _Kind.all;

  /// null = all batches, '' = general farm expenses, otherwise a batch id.
  String? _batchFilter;

  @override
  Widget build(BuildContext context) {
    final expenses = ref.watch(allExpensesProvider).valueOrNull ?? const [];
    final incomes = ref.watch(allIncomesProvider).valueOrNull ?? const [];
    final batches = ref.watch(batchesProvider).valueOrNull ?? const [];
    final totals = ref.watch(monthTotalsProvider).valueOrNull;
    final names = {for (final b in batches) b.id: b.name};

    final entries = <LedgerEntry>[
      if (_kind != _Kind.income) for (final e in expenses) LedgerEntry.expense(e, names[e.batchId]),
      if (_kind != _Kind.expense) for (final i in incomes) LedgerEntry.income(i, names[i.batchId]),
    ].where((e) {
      if (_batchFilter == null) return true;
      if (_batchFilter!.isEmpty) return e.batchId == null;
      return e.batchId == _batchFilter;
    }).toList()
      ..sort((a, b) {
        final c = b.date.compareTo(a.date);
        return c != 0 ? c : b.createdAt.compareTo(a.createdAt);
      });

    // Group by day.
    final groups = <DateTime, List<LedgerEntry>>{};
    for (final e in entries) {
      groups.putIfAbsent(dateOnly(e.date), () => []).add(e);
    }

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            Row(children: [
              Expanded(child: Text('হিসাব', style: AppFonts.heading(size: 30, weight: FontWeight.w800))),
              IconButton(
                tooltip: 'রিপোর্ট',
                icon: const Icon(Icons.insert_chart_outlined, color: AppColors.green, size: 28),
                onPressed: () => context.push(Routes.reports),
              ),
            ]),
            Text('এই মাস · ${bnMonths[DateTime.now().month - 1]}', style: AppFonts.muted(size: 15)),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(
                child: StatTile(
                    label: 'আয়', value: bnTaka(totals?.income ?? 0), valueColor: AppColors.green, valueSize: 22),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: StatTile(
                    label: 'খরচ',
                    value: bnTaka(totals?.expense ?? 0),
                    tone: TileTone.red,
                    valueColor: AppColors.redDark,
                    valueSize: 22),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: StatTile(
                    label: 'বাকি', value: bnTaka(totals?.due ?? 0), tone: TileTone.yellow, valueSize: 22),
              ),
            ]),
            const SizedBox(height: 14),
            Segmented<_Kind>(
              options: _Kind.values,
              labelOf: (k) => switch (k) { _Kind.all => 'সব', _Kind.expense => 'খরচ', _Kind.income => 'আয়' },
              selected: _kind,
              onChanged: (k) => setState(() => _kind = k),
            ),
            const SizedBox(height: 10),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(children: [
                Pill('সব ব্যাচ', small: true, selected: _batchFilter == null,
                    onTap: () => setState(() => _batchFilter = null)),
                const SizedBox(width: 8),
                Pill('সাধারণ খরচ', small: true, selected: _batchFilter == '',
                    onTap: () => setState(() => _batchFilter = '')),
                for (final b in batches.where((b) => b.isActive)) ...[
                  const SizedBox(width: 8),
                  Pill(b.name, small: true, selected: _batchFilter == b.id,
                      onTap: () => setState(() => _batchFilter = b.id)),
                ],
              ]),
            ),
            const SizedBox(height: 14),
            if (entries.isEmpty)
              const EmptyState(
                asset: 'assets/svg/wallet.svg',
                title: 'এখনো কোনো হিসাব নেই',
                message: 'নিচের ➕ বাটন থেকে খরচ বা বিক্রি যোগ করুন',
              )
            else
              for (final day in groups.keys) ...[
                Padding(
                  padding: const EdgeInsets.only(top: 4, bottom: 6),
                  child: Text(bnRelativeDay(day) == 'আজ' ? 'আজ, ${bnDate(day, withYear: false)}' : bnRelativeDay(day),
                      style: AppFonts.body(size: 15, weight: FontWeight.w700, color: AppColors.textSub)),
                ),
                KCard(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
                  child: Column(children: [
                    for (var i = 0; i < groups[day]!.length; i++) ...[
                      if (i > 0) const RowDivider(),
                      LedgerRow(entry: groups[day]![i]),
                    ],
                  ]),
                ),
                const SizedBox(height: 12),
              ],
          ],
        ),
      ),
    );
  }
}

class LedgerRow extends ConsumerWidget {
  const LedgerRow({super.key, required this.entry});
  final LedgerEntry entry;

  Future<void> _confirmDelete(BuildContext context, WidgetRef ref) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: AppColors.cream,
        title: Text('মুছে ফেলবেন?', style: AppFonts.heading(size: 22)),
        content: Text('${entry.title} · ${bnTaka(entry.amount)}', style: AppFonts.body()),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('না')),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('মুছুন', style: TextStyle(color: AppColors.red)),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final repo = ref.read(financeRepoProvider);
    if (entry.isIncome) {
      await repo.deleteIncome(entry.id);
    } else {
      await repo.deleteExpense(entry.id);
    }
    if (context.mounted) showToast(context, 'মুছে ফেলা হয়েছে');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final color = entry.isIncome ? AppColors.green : (entry.companySupplied ? AppColors.textMuted : AppColors.redDark);
    final amount = entry.companySupplied
        ? bnTaka(entry.amount)
        : (entry.isIncome ? '+${bnTaka(entry.amount)}' : '−${bnTaka(entry.amount)}');
    return InkWell(
      onLongPress: () => _confirmDelete(context, ref),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(children: [
          Sq(icon: entry.icon, tone: entry.isIncome ? Tone.green : Tone.red),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Flexible(
                  child: Text(entry.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppFonts.body(size: 16, weight: FontWeight.w600)),
                ),
                if (entry.isDue) ...[const SizedBox(width: 6), const Tag('বাকি', tone: Tone.yellow)],
              ]),
              Text(entry.subtitle,
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: AppFonts.muted(size: 13)),
            ]),
          ),
          const SizedBox(width: 8),
          Text(amount, style: AppFonts.number(size: 19, color: color)),
        ]),
      ),
    );
  }
}
