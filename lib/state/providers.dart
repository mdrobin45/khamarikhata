/// Riverpod providers: services, data queries and derived summaries.
///
/// Data providers watch [dbTickProvider], which ticks after every local write,
/// so screens refresh by themselves when something is saved or synced.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/bn.dart';
import '../core/calc.dart';
import '../core/domain.dart';
import '../data/auth/auth_service.dart';
import '../data/db/app_database.dart';
import '../data/models/models.dart';
import '../data/notifications/reminder_service.dart';
import '../data/repositories/repositories.dart';
import '../data/sync/sync_service.dart';

// ---------------------------------------------------------------------------
// Services (overridden in main.dart once they are created)
// ---------------------------------------------------------------------------

final databaseProvider = Provider<AppDatabase>((ref) => throw UnimplementedError());
final prefsProvider = Provider<SharedPreferences>((ref) => throw UnimplementedError());
final authServiceProvider = Provider<AuthService>((ref) => throw UnimplementedError());
final syncServiceProvider = Provider<SyncService>((ref) => throw UnimplementedError());
final reminderServiceProvider = Provider<ReminderService>((ref) => throw UnimplementedError());
/// ChangeNotifierProvider so widgets that watch it rebuild when the login
/// mode, onboarding flag or settings change.
final sessionProvider = ChangeNotifierProvider<Session>((ref) => throw UnimplementedError());

final farmRepoProvider = Provider((ref) => FarmRepository(ref.watch(databaseProvider)));
final batchRepoProvider = Provider((ref) => BatchRepository(ref.watch(databaseProvider)));
final logRepoProvider = Provider((ref) => DailyLogRepository(ref.watch(databaseProvider)));
final financeRepoProvider = Provider((ref) => FinanceRepository(ref.watch(databaseProvider)));
final vaccineRepoProvider = Provider((ref) => VaccineRepository(ref.watch(databaseProvider)));
final medicationRepoProvider = Provider((ref) => MedicationRepository(ref.watch(databaseProvider)));
final hatchRepoProvider = Provider((ref) => HatchRepository(ref.watch(databaseProvider)));
final stockRepoProvider = Provider((ref) => StockRepository(ref.watch(databaseProvider)));

/// Ticks after every local database write.
final dbTickProvider = StreamProvider<int>((ref) async* {
  final db = ref.watch(databaseProvider);
  var tick = 0;
  yield tick;
  await for (final _ in db.changes) {
    yield ++tick;
  }
});

final syncStateProvider = StreamProvider<SyncState>((ref) async* {
  final sync = ref.watch(syncServiceProvider);
  yield sync.current;
  yield* sync.states;
});

// ---------------------------------------------------------------------------
// Session: onboarding flag and login mode, stored in SharedPreferences
// ---------------------------------------------------------------------------

enum LoginMode { none, guest, google }

/// Small ChangeNotifier the router listens to for redirects.
class Session extends ChangeNotifier {
  Session(this._prefs);
  final SharedPreferences _prefs;

  static const _onboardedKey = 'session.onboarded';
  static const _modeKey = 'session.mode';
  static const _bagKgKey = 'settings.bagKg';

  bool get onboarded => _prefs.getBool(_onboardedKey) ?? false;

  LoginMode get mode => LoginMode.values.firstWhere(
        (m) => m.name == _prefs.getString(_modeKey),
        orElse: () => LoginMode.none,
      );

  double get bagKg => _prefs.getDouble(_bagKgKey) ?? defaultBagKg;

  Future<void> setMode(LoginMode m) async {
    await _prefs.setString(_modeKey, m.name);
    notifyListeners();
  }

  Future<void> setOnboarded(bool v) async {
    await _prefs.setBool(_onboardedKey, v);
    notifyListeners();
  }

  Future<void> setBagKg(double kg) async {
    await _prefs.setDouble(_bagKgKey, kg);
    notifyListeners();
  }

  /// Back to the welcome screen (after logout with local data cleared).
  Future<void> reset() async {
    await _prefs.remove(_onboardedKey);
    await _prefs.remove(_modeKey);
    notifyListeners();
  }
}

// ---------------------------------------------------------------------------
// Data
// ---------------------------------------------------------------------------

final farmProvider = FutureProvider<Farm?>((ref) async {
  ref.watch(dbTickProvider);
  return ref.watch(farmRepoProvider).current();
});

final batchesProvider = FutureProvider<List<Batch>>((ref) async {
  ref.watch(dbTickProvider);
  return ref.watch(batchRepoProvider).all();
});

final batchProvider = FutureProvider.family<Batch?, String>((ref, id) async {
  ref.watch(dbTickProvider);
  return ref.watch(batchRepoProvider).byId(id);
});

final batchLogsProvider = FutureProvider.family<List<DailyLog>, String>((ref, id) async {
  ref.watch(dbTickProvider);
  return ref.watch(logRepoProvider).forBatch(id);
});

final batchExpensesProvider = FutureProvider.family<List<Expense>, String>((ref, id) async {
  ref.watch(dbTickProvider);
  return ref.watch(financeRepoProvider).expenses(batchId: id);
});

final batchIncomesProvider = FutureProvider.family<List<Income>, String>((ref, id) async {
  ref.watch(dbTickProvider);
  return ref.watch(financeRepoProvider).incomes(batchId: id);
});

final allExpensesProvider = FutureProvider<List<Expense>>((ref) async {
  ref.watch(dbTickProvider);
  return ref.watch(financeRepoProvider).expenses();
});

final allIncomesProvider = FutureProvider<List<Income>>((ref) async {
  ref.watch(dbTickProvider);
  return ref.watch(financeRepoProvider).incomes();
});

final allLogsProvider = FutureProvider<List<DailyLog>>((ref) async {
  ref.watch(dbTickProvider);
  return ref.watch(logRepoProvider).all();
});

final hatchBatchesProvider = FutureProvider<List<HatchBatch>>((ref) async {
  ref.watch(dbTickProvider);
  return ref.watch(hatchRepoProvider).all();
});

/// Eggs each batch sent to the farm's own incubator, by batch id.
final eggsToHatcheryProvider = FutureProvider<Map<String, int>>((ref) async {
  final hatches = await ref.watch(hatchBatchesProvider.future);
  final out = <String, int>{};
  for (final h in hatches.where((h) => h.ownEggs && h.sourceBatchId != null)) {
    out[h.sourceBatchId!] = (out[h.sourceBatchId!] ?? 0) + h.eggCount;
  }
  return out;
});

final allHatchStatsProvider = FutureProvider<List<HatchStats>>((ref) async {
  return computeHatchStats(
    hatches: await ref.watch(hatchBatchesProvider.future),
    expenses: await ref.watch(allExpensesProvider.future),
    incomes: await ref.watch(allIncomesProvider.future),
    batches: await ref.watch(batchesProvider.future),
  );
});

final hatchStatsProvider = FutureProvider.family<HatchStats?, String>((ref, id) async {
  final all = await ref.watch(allHatchStatsProvider.future);
  return all.where((s) => s.hatch.id == id).firstOrNull;
});

/// Stats for every batch, computed in one pass over all records.
final allBatchStatsProvider = FutureProvider<List<BatchStats>>((ref) async {
  final batches = await ref.watch(batchesProvider.future);
  final logs = await ref.watch(allLogsProvider.future);
  final expenses = await ref.watch(allExpensesProvider.future);
  final incomes = await ref.watch(allIncomesProvider.future);
  final toHatchery = await ref.watch(eggsToHatcheryProvider.future);

  List<T> of<T>(List<T> items, String? Function(T) batchIdOf, String id) =>
      items.where((e) => batchIdOf(e) == id).toList();

  return [
    for (final b in batches)
      computeBatchStats(
        batch: b,
        logs: of(logs, (l) => l.batchId, b.id),
        expenses: of(expenses, (e) => e.batchId, b.id),
        incomes: of(incomes, (i) => i.batchId, b.id),
        eggsToHatchery: toHatchery[b.id] ?? 0,
      ),
  ];
});

final batchStatsProvider = FutureProvider.family<BatchStats?, String>((ref, id) async {
  final batch = await ref.watch(batchProvider(id).future);
  if (batch == null) return null;
  final logs = await ref.watch(batchLogsProvider(id).future);
  final expenses = await ref.watch(batchExpensesProvider(id).future);
  final incomes = await ref.watch(batchIncomesProvider(id).future);
  final toHatchery = await ref.watch(eggsToHatcheryProvider.future);
  return computeBatchStats(
      batch: batch, logs: logs, expenses: expenses, incomes: incomes, eggsToHatchery: toHatchery[id] ?? 0);
});

// ---------------------------------------------------------------------------
// Farm-wide summaries (home screen and accounts)
// ---------------------------------------------------------------------------

class MoneyTotals {
  const MoneyTotals({required this.income, required this.expense, required this.due});
  final double income;
  final double expense;

  /// Unpaid expenses marked "বাকি".
  final double due;
}

/// Income and own expenses for the current month.
final monthTotalsProvider = FutureProvider<MoneyTotals>((ref) async {
  final expenses = await ref.watch(allExpensesProvider.future);
  final incomes = await ref.watch(allIncomesProvider.future);
  final now = DateTime.now();
  bool thisMonth(DateTime d) => d.year == now.year && d.month == now.month;
  return MoneyTotals(
    income: incomes.where((i) => thisMonth(i.date)).fold(0.0, (s, i) => s + i.amount),
    expense: expenses
        .where((e) => thisMonth(e.date) && !e.isCompanySupplied && !e.isInternalTransfer)
        .fold(0.0, (s, e) => s + e.amount),
    due: expenses
        .where((e) => e.paymentMethod == PaymentMethod.due && !e.isCompanySupplied)
        .fold(0.0, (s, e) => s + e.amount),
  );
});

final stockMovesProvider = FutureProvider<List<StockMove>>((ref) async {
  ref.watch(dbTickProvider);
  return ref.watch(stockRepoProvider).all();
});

/// Egg stock for the whole farm (pieces).
final eggStockProvider = FutureProvider<int>((ref) async {
  final s = await ref.watch(eggStockSummaryProvider(null).future);
  return s.stock;
});

/// Egg stock breakdown, for one batch or (null) the whole farm.
final eggStockSummaryProvider = FutureProvider.family<EggStockSummary, String?>((ref, batchId) async {
  return computeEggStock(
    logs: await ref.watch(allLogsProvider.future),
    incomes: await ref.watch(allIncomesProvider.future),
    hatches: await ref.watch(hatchBatchesProvider.future),
    moves: await ref.watch(stockMovesProvider.future),
    batchId: batchId,
  );
});

final feedStockSummaryProvider = FutureProvider<FeedStockSummary>((ref) async {
  return computeFeedStock(
    logs: await ref.watch(allLogsProvider.future),
    expenses: await ref.watch(allExpensesProvider.future),
    moves: await ref.watch(stockMovesProvider.future),
  );
});

final feedStockKgProvider = FutureProvider<double>((ref) async {
  final s = await ref.watch(feedStockSummaryProvider.future);
  return s.stockKg;
});

final batchVaccinationsProvider = FutureProvider.family<List<Vaccination>, String>((ref, id) async {
  ref.watch(dbTickProvider);
  return ref.watch(vaccineRepoProvider).forBatch(id);
});

final allVaccinationsProvider = FutureProvider<List<Vaccination>>((ref) async {
  ref.watch(dbTickProvider);
  return ref.watch(vaccineRepoProvider).all();
});

final batchMedicationsProvider = FutureProvider.family<List<Medication>, String>((ref, id) async {
  ref.watch(dbTickProvider);
  return ref.watch(medicationRepoProvider).forBatch(id);
});

enum TaskKind { entry, vaccine, hatch }

/// One item in the home screen's "আজকের কাজ" list.
class TodayTask {
  const TodayTask({required this.text, required this.kind, this.batchId, this.sub, this.overdue = false});

  /// Main line, e.g. "ভ্যাকসিন: ফাউল পক্স".
  final String text;

  /// Second line: batch or hatch name (and "দেরি হয়েছে" / "আজ" via [overdue]).
  final String? sub;
  final bool overdue;
  final TaskKind kind;

  /// Batch id, or the hatch batch id for [TaskKind.hatch].
  final String? batchId;
}

String hatchStepLabel(HatchStep s) => switch (s) {
      HatchStep.candle1 => 'ক্যান্ডলিং-১',
      HatchStep.candle2 => 'ক্যান্ডলিং-২',
      HatchStep.hatch => 'ফোটার দিন',
      HatchStep.done => 'শেষ',
    };

final todayTasksProvider = FutureProvider<List<TodayTask>>((ref) async {
  final stats = await ref.watch(allBatchStatsProvider.future);
  final vaccines = await ref.watch(allVaccinationsProvider.future);
  final today = dateOnly(DateTime.now());
  final activeById = {
    for (final s in stats.where((s) => s.batch.isActive)) s.batch.id: s.batch,
  };
  final tasks = <TodayTask>[];

  // Vaccines due today or overdue, for active batches.
  for (final v in vaccines) {
    final b = activeById[v.batchId];
    if (b == null || !v.isDue(today)) continue;
    final when = v.isOverdue(today) ? 'দেরি হয়েছে' : 'আজ';
    tasks.add(TodayTask(
      text: 'ভ্যাকসিন: ${v.name}',
      sub: '${b.name} · $when',
      overdue: v.isOverdue(today),
      kind: TaskKind.vaccine,
      batchId: b.id,
    ));
  }

  // Hatchery steps due today or late.
  final hatches = await ref.watch(hatchBatchesProvider.future);
  for (final h in hatches) {
    final due = h.nextStepDue;
    if (due == null || due.isAfter(today)) continue;
    final when = due.isBefore(today) ? 'দেরি হয়েছে' : 'আজ';
    tasks.add(TodayTask(
      text: hatchStepLabel(h.nextStep),
      sub: '${h.name} · $when',
      overdue: due.isBefore(today),
      kind: TaskKind.hatch,
      batchId: h.id,
    ));
  }

  for (final s in stats.where((s) => s.batch.isActive)) {
    if (s.todayLog == null) {
      tasks.add(TodayTask(
        text: s.entryMissing ? 'গতকালের এন্ট্রি বাকি' : 'আজকের এন্ট্রি দিন',
        sub: s.batch.name,
        overdue: s.entryMissing,
        kind: TaskKind.entry,
        batchId: s.batch.id,
      ));
    }
  }
  return tasks;
});

/// Suggests the next batch name, e.g. "ব্রয়লার ব্যাচ-৬".
final suggestedBatchNameProvider = FutureProvider.family<String, BirdType>((ref, type) async {
  ref.watch(dbTickProvider);
  final n = await ref.watch(batchRepoProvider).countByType(type);
  return '${type.shortLabel} ব্যাচ-${bnDigits(n + 1)}';
});
