/// Monthly report figures. Pure functions, unit tested.
library;

import '../data/models/models.dart';
import 'domain.dart';

/// Expense groups shown in "খরচ কোথায় গেল".
enum ExpenseGroup {
  feed('খাবার'),
  chicks('বাচ্চা কেনা'),
  medicine('ঔষধ ও ভ্যাকসিন'),
  labour('লেবার / বেতন'),
  hatchery('ডিম কেনা (হ্যাচারি)'),
  other('বিদ্যুৎ ও অন্যান্য');

  const ExpenseGroup(this.label);
  final String label;

  static ExpenseGroup of(ExpenseCategory c) => switch (c) {
        ExpenseCategory.feed => feed,
        ExpenseCategory.chicks => chicks,
        ExpenseCategory.medicine || ExpenseCategory.vaccine => medicine,
        ExpenseCategory.labour => labour,
        ExpenseCategory.eggPurchase => hatchery,
        _ => other,
      };
}

/// Income groups shown in "আয় এলো কোথা থেকে".
enum IncomeGroup {
  eggs('ডিম বিক্রি', 'assets/svg/eggs.svg'),
  birds('মুরগি বিক্রি', 'assets/svg/hen-layer.svg'),
  company('কোম্পানির পেমেন্ট', 'assets/svg/handshake.svg'),
  byproducts('বিষ্ঠা ও খালি বস্তা', 'assets/svg/sack.svg'),
  chicks('বাচ্চা বিক্রি', 'assets/svg/chick.svg'),
  other('অন্যান্য', 'assets/svg/coins-g.svg');

  const IncomeGroup(this.label, this.asset);
  final String label;
  final String asset;

  static IncomeGroup of(IncomeCategory c) => switch (c) {
        IncomeCategory.eggs => eggs,
        IncomeCategory.birds || IncomeCategory.spentHens || IncomeCategory.companyPickup => birds,
        IncomeCategory.companyPayment => company,
        IncomeCategory.manure || IncomeCategory.sacks => byproducts,
        IncomeCategory.chicks => chicks,
        IncomeCategory.other => other,
      };
}

/// Money the farm itself spent: excludes feed/medicine the contract company
/// supplied and chicks moved from the farm's own hatchery.
bool countsAsSpending(Expense e) => !e.isCompanySupplied && !e.isInternalTransfer;

class MonthFigures {
  MonthFigures(this.year, this.month);
  final int year;
  final int month;
  double income = 0;
  double expense = 0;
  final Map<ExpenseGroup, double> byExpense = {};
  final Map<IncomeGroup, double> byIncome = {};

  double get profit => income - expense;
  DateTime get start => DateTime(year, month);

  /// Expense groups, largest first, without empty ones.
  List<MapEntry<ExpenseGroup, double>> get expenseGroups =>
      byExpense.entries.where((e) => e.value > 0).toList()..sort((a, b) => b.value.compareTo(a.value));

  List<MapEntry<IncomeGroup, double>> get incomeGroups =>
      byIncome.entries.where((e) => e.value > 0).toList()..sort((a, b) => b.value.compareTo(a.value));
}

/// Figures for [count] months ending with [lastMonth] (oldest first).
List<MonthFigures> monthlyFigures({
  required List<Expense> expenses,
  required List<Income> incomes,
  required DateTime lastMonth,
  int count = 6,
}) {
  final months = [
    for (var i = count - 1; i >= 0; i--)
      MonthFigures(DateTime(lastMonth.year, lastMonth.month - i).year, DateTime(lastMonth.year, lastMonth.month - i).month),
  ];
  MonthFigures? find(DateTime d) {
    for (final m in months) {
      if (m.year == d.year && m.month == d.month) return m;
    }
    return null;
  }

  for (final e in expenses.where(countsAsSpending)) {
    final m = find(e.date);
    if (m == null) continue;
    m.expense += e.amount;
    final g = ExpenseGroup.of(e.category);
    m.byExpense[g] = (m.byExpense[g] ?? 0) + e.amount;
  }
  for (final i in incomes) {
    final m = find(i.date);
    if (m == null || i.amount == 0) continue;
    m.income += i.amount;
    final g = IncomeGroup.of(i.category);
    m.byIncome[g] = (m.byIncome[g] ?? 0) + i.amount;
  }
  return months;
}

/// Month of the earliest record, so the month picker does not go further back.
DateTime? firstRecordMonth(List<Expense> expenses, List<Income> incomes) {
  DateTime? first;
  for (final d in [...expenses.map((e) => e.date), ...incomes.map((i) => i.date)]) {
    if (first == null || d.isBefore(first)) first = d;
  }
  return first == null ? null : DateTime(first.year, first.month);
}
