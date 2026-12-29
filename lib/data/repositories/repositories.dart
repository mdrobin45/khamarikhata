import 'package:uuid/uuid.dart';

import '../../core/bn.dart';
import '../../core/domain.dart';
import '../../core/vaccine_schedules.dart';
import '../db/app_database.dart';
import '../models/models.dart';

const _uuid = Uuid();
String newId() => _uuid.v4();

const _live = 'deletedAt IS NULL';

class FarmRepository {
  FarmRepository(this._db);
  final AppDatabase _db;

  /// The farm in use. If sync brought in more than one, the most recently
  /// updated wins (multi-farm support comes later).
  Future<Farm?> current() async {
    final rows = await _db.db.query('farms', where: _live, orderBy: 'updatedAt DESC', limit: 1);
    return rows.isEmpty ? null : Farm.fromMap(rows.first);
  }

  Future<void> save(Farm farm) => _db.save('farms', farm.toMap());

  /// After merging guest data with the cloud there can be two farms. Keeps
  /// the oldest (normally the cloud one), adds the other's bird types and
  /// moves its batches over, then deletes the extra farm.
  Future<void> consolidate() async {
    final rows = await _db.db.query('farms', where: _live, orderBy: 'createdAt ASC');
    if (rows.length < 2) return;
    final keep = Farm.fromMap(rows.first);
    final birds = {...keep.birdTypes};
    var business = keep.business;
    for (final r in rows.skip(1)) {
      final other = Farm.fromMap(r);
      birds.addAll(other.birdTypes);
      if (other.business != business) business = FarmBusiness.both;
      final batches = await _db.db.query('batches', columns: ['id'], where: 'farmId = ?', whereArgs: [other.id]);
      for (final b in batches) {
        await _db.db.update('batches',
            {'farmId': keep.id, 'updatedAt': DateTime.now().millisecondsSinceEpoch, 'dirty': 1},
            where: 'id = ?', whereArgs: [b['id']]);
      }
      await _db.softDelete('farms', other.id);
    }
    await save(Farm(
      id: keep.id,
      name: keep.name,
      ownerName: keep.ownerName,
      address: keep.address,
      phone: keep.phone,
      birdTypes: birds,
      business: business,
    ));
    _db.notify('batches');
  }
}

class BatchRepository {
  BatchRepository(this._db);
  final AppDatabase _db;

  Future<List<Batch>> all() async {
    final rows = await _db.db.query('batches', where: _live, orderBy: 'startDate DESC, createdAt DESC');
    return rows.map(Batch.fromMap).toList();
  }

  Future<Batch?> byId(String id) async {
    final rows = await _db.db.query('batches', where: 'id = ? AND $_live', whereArgs: [id]);
    return rows.isEmpty ? null : Batch.fromMap(rows.first);
  }

  Future<int> countByType(BirdType type) async {
    final r = await _db.db.rawQuery(
        'SELECT COUNT(*) AS c FROM batches WHERE birdType = ? AND $_live', [type.code]);
    return (r.first['c'] as int?) ?? 0;
  }

  /// Saves a new batch. For own-money batches with a chick price, the chick
  /// purchase is added as an expense automatically.
  Future<void> create(Batch batch) async {
    await _db.save('batches', batch.toMap());
    final price = batch.chickPrice;
    if (price != null && price > 0 && batch.initialCount > 0) {
      await _db.save(
        'expenses',
        Expense(
          id: newId(),
          batchId: batch.id,
          date: batch.startDate,
          category: ExpenseCategory.chicks,
          amount: price * batch.initialCount,
          quantity: batch.initialCount.toDouble(),
          unit: 'টি',
          unitPrice: price,
          supplier: batch.supplier,
          isCompanySupplied: false,
          // Chicks from the farm's own hatchery: an internal transfer.
          hatchBatchId: batch.sourceHatchBatchId,
        ).toMap(),
      );
    }
    await VaccineRepository(_db).createDefaults(batch);
  }

  Future<void> update(Batch batch) => _db.save('batches', batch.toMap());

  Future<void> close(Batch batch, DateTime on) =>
      update(batch.copyWith(status: BatchStatus.closed, closedAt: on));

  Future<void> reopen(Batch batch) => _db.save(
      'batches',
      {...batch.toMap(), 'status': BatchStatus.active.code, 'closedAt': null});

  Future<void> delete(String id) => _db.softDelete('batches', id);
}

class DailyLogRepository {
  DailyLogRepository(this._db);
  final AppDatabase _db;

  Future<List<DailyLog>> forBatch(String batchId) async {
    final rows = await _db.db.query('daily_logs',
        where: 'batchId = ? AND $_live', whereArgs: [batchId], orderBy: 'date DESC');
    return rows.map(DailyLog.fromMap).toList();
  }

  Future<List<DailyLog>> all() async {
    final rows = await _db.db.query('daily_logs', where: _live);
    return rows.map(DailyLog.fromMap).toList();
  }

  /// One daily record per batch per day.
  Future<DailyLog?> forDay(String batchId, DateTime date) async {
    final rows = await _db.db.query('daily_logs',
        where: 'batchId = ? AND date = ? AND $_live', whereArgs: [batchId, dbDate(date)], limit: 1);
    return rows.isEmpty ? null : DailyLog.fromMap(rows.first);
  }

  Future<void> save(DailyLog log) => _db.save('daily_logs', log.toMap());

  Future<void> delete(String id) => _db.softDelete('daily_logs', id);
}

class FinanceRepository {
  FinanceRepository(this._db);
  final AppDatabase _db;

  Future<List<Expense>> expenses({String? batchId}) async {
    final rows = await _db.db.query('expenses',
        where: batchId == null ? _live : 'batchId = ? AND $_live',
        whereArgs: batchId == null ? null : [batchId],
        orderBy: 'date DESC, createdAt DESC');
    return rows.map(Expense.fromMap).toList();
  }

  Future<List<Income>> incomes({String? batchId}) async {
    final rows = await _db.db.query('incomes',
        where: batchId == null ? _live : 'batchId = ? AND $_live',
        whereArgs: batchId == null ? null : [batchId],
        orderBy: 'date DESC, createdAt DESC');
    return rows.map(Income.fromMap).toList();
  }

  Future<List<Expense>> expensesForHatch(String hatchId) async {
    final rows = await _db.db.query('expenses',
        where: 'hatchBatchId = ? AND batchId IS NULL AND $_live',
        whereArgs: [hatchId],
        orderBy: 'date ASC, createdAt ASC');
    return rows.map(Expense.fromMap).toList();
  }

  Future<List<Income>> incomesForHatch(String hatchId) async {
    final rows = await _db.db.query('incomes',
        where: 'hatchBatchId = ? AND $_live', whereArgs: [hatchId], orderBy: 'date ASC, createdAt ASC');
    return rows.map(Income.fromMap).toList();
  }

  Future<void> saveExpense(Expense e) => _db.save('expenses', e.toMap());
  Future<void> saveIncome(Income i) => _db.save('incomes', i.toMap());
  Future<void> deleteExpense(String id) => _db.softDelete('expenses', id);
  Future<void> deleteIncome(String id) => _db.softDelete('incomes', id);

  /// Recent distinct suppliers for a category (for "আগের:" suggestions).
  Future<List<String>> recentSuppliers(ExpenseCategory category, {int limit = 4}) async {
    final rows = await _db.db.rawQuery(
        'SELECT supplier, MAX(createdAt) AS t FROM expenses '
        'WHERE category = ? AND supplier IS NOT NULL AND $_live '
        'GROUP BY supplier ORDER BY t DESC LIMIT ?',
        [category.code, limit]);
    return rows.map((r) => r['supplier'] as String).toList();
  }

  /// Recent distinct buyers (for "আগের:" suggestions).
  Future<List<String>> recentBuyers({int limit = 4}) async {
    final rows = await _db.db.rawQuery(
        'SELECT buyer, MAX(createdAt) AS t FROM incomes '
        'WHERE buyer IS NOT NULL AND $_live '
        'GROUP BY buyer ORDER BY t DESC LIMIT ?',
        [limit]);
    return rows.map((r) => r['buyer'] as String).toList();
  }
}

class VaccineRepository {
  VaccineRepository(this._db);
  final AppDatabase _db;

  Future<List<Vaccination>> forBatch(String batchId) async {
    final rows = await _db.db.query('vaccinations',
        where: 'batchId = ? AND $_live', whereArgs: [batchId], orderBy: 'dueDate ASC, dayOfAge ASC');
    return rows.map(Vaccination.fromMap).toList();
  }

  Future<List<Vaccination>> all() async {
    final rows = await _db.db.query('vaccinations', where: _live, orderBy: 'dueDate ASC');
    return rows.map(Vaccination.fromMap).toList();
  }

  Future<void> save(Vaccination v) => _db.save('vaccinations', v.toMap());

  Future<void> delete(String id) => _db.softDelete('vaccinations', id);

  /// Adds the default schedule for the batch's bird type. Doses meant for an
  /// age before the birds arrived (e.g. pullets bought older) are left out.
  /// Returns how many were added.
  Future<int> createDefaults(Batch batch) async {
    final templates = defaultVaccineSchedules[batch.birdType] ?? const <VaccineTemplate>[];
    var added = 0;
    for (final t in templates) {
      if (t.dayOfAge < batch.startAgeDays) continue;
      await _db.save(
        'vaccinations',
        Vaccination(
          id: newId(),
          batchId: batch.id,
          name: t.name,
          disease: t.disease,
          dayOfAge: t.dayOfAge,
          dueDate: vaccineDueDate(batch.startDate, batch.startAgeDays, t.dayOfAge),
          method: t.method,
        ).toMap(),
      );
      added++;
    }
    return added;
  }

  /// Marks a dose as given. A cost creates a vaccine expense on the batch
  /// (flagged company-supplied for contract batches when chosen).
  Future<void> markDone(
    Vaccination v, {
    required DateTime date,
    String? method,
    double? cost,
    bool companySupplied = false,
    String? notes,
  }) async {
    String? expenseId = v.expenseId;
    if (expenseId != null) {
      await _db.softDelete('expenses', expenseId);
      expenseId = null;
    }
    if (cost != null && cost > 0) {
      expenseId = newId();
      await _db.save(
        'expenses',
        Expense(
          id: expenseId,
          batchId: v.batchId,
          date: date,
          category: ExpenseCategory.vaccine,
          amount: cost,
          notes: v.name,
          isCompanySupplied: companySupplied,
        ).toMap(),
      );
    }
    await save(v.withStatus(
      VaccineStatus.done,
      givenDate: date,
      expenseId: expenseId,
      method: method,
      notes: notes,
    ));
  }

  Future<void> skip(Vaccination v) async {
    if (v.expenseId != null) await _db.softDelete('expenses', v.expenseId!);
    await save(v.withStatus(VaccineStatus.skipped));
  }

  /// Back to pending; removes the cost recorded with it.
  Future<void> undo(Vaccination v) async {
    if (v.expenseId != null) await _db.softDelete('expenses', v.expenseId!);
    await save(v.withStatus(VaccineStatus.pending));
  }

  /// Moves a pending dose to another day ("পরে দেব").
  Future<void> postpone(Vaccination v, Batch batch, DateTime newDate) => save(v.withStatus(
        VaccineStatus.pending,
        dueDate: newDate,
        dayOfAge: batch.ageDays(newDate),
      ));
}

class MedicationRepository {
  MedicationRepository(this._db);
  final AppDatabase _db;

  Future<List<Medication>> forBatch(String batchId) async {
    final rows = await _db.db.query('medications',
        where: 'batchId = ? AND $_live', whereArgs: [batchId], orderBy: 'startDate DESC, createdAt DESC');
    return rows.map(Medication.fromMap).toList();
  }

  Future<void> save(Medication m) => _db.save('medications', m.toMap());

  Future<void> delete(String id) => _db.softDelete('medications', id);
}

class HatchRepository {
  HatchRepository(this._db);
  final AppDatabase _db;

  Future<List<HatchBatch>> all() async {
    final rows = await _db.db.query('hatch_batches', where: _live, orderBy: 'setDate DESC, createdAt DESC');
    return rows.map(HatchBatch.fromMap).toList();
  }

  Future<HatchBatch?> byId(String id) async {
    final rows = await _db.db.query('hatch_batches', where: 'id = ? AND $_live', whereArgs: [id]);
    return rows.isEmpty ? null : HatchBatch.fromMap(rows.first);
  }

  /// "হ্যাচ-৮"
  Future<String> nextName() async {
    final r = await _db.db.rawQuery('SELECT COUNT(*) AS c FROM hatch_batches');
    final n = ((r.first['c'] as int?) ?? 0) + 1;
    return 'হ্যাচ-${bnDigits(n)}';
  }

  /// Saves a new setting. Bought eggs with a price become an "ডিম কেনা"
  /// expense of this hatch.
  Future<void> create(HatchBatch h, {PaymentMethod payment = PaymentMethod.cash}) async {
    await _db.save('hatch_batches', h.toMap());
    final price = h.eggPrice;
    if (!h.ownEggs && price != null && price > 0) {
      await _db.save(
        'expenses',
        Expense(
          id: newId(),
          hatchBatchId: h.id,
          date: h.setDate,
          category: ExpenseCategory.eggPurchase,
          amount: price * h.eggCount,
          quantity: h.eggCount.toDouble(),
          unit: 'পিস',
          unitPrice: price,
          supplier: h.supplier,
          paymentMethod: payment,
          notes: h.name,
        ).toMap(),
      );
    }
  }

  Future<void> update(HatchBatch h) => _db.save('hatch_batches', h.toMap());

  /// Deletes the hatch with its own costs and chick sales. Batches started
  /// from it keep their chick cost.
  Future<void> delete(String id) async {
    for (final table in ['expenses', 'incomes']) {
      final rows = await _db.db.query(table,
          columns: ['id'],
          where: 'hatchBatchId = ? AND batchId IS NULL AND $_live',
          whereArgs: [id]);
      for (final r in rows) {
        await _db.softDelete(table, r['id'] as String);
      }
    }
    await _db.softDelete('hatch_batches', id);
  }

  Future<void> addCost(HatchBatch h, ExpenseCategory category, double amount, DateTime date,
          {PaymentMethod payment = PaymentMethod.cash}) =>
      _db.save(
        'expenses',
        Expense(
          id: newId(),
          hatchBatchId: h.id,
          date: date,
          category: category,
          amount: amount,
          paymentMethod: payment,
          notes: h.name,
        ).toMap(),
      );

  Future<void> sellChicks(HatchBatch h,
          {required int count,
          required double rate,
          required DateTime date,
          String? buyer,
          PaymentMethod payment = PaymentMethod.cash}) =>
      _db.save(
        'incomes',
        Income(
          id: newId(),
          hatchBatchId: h.id,
          date: date,
          category: IncomeCategory.chicks,
          quantity: count.toDouble(),
          unit: 'টি',
          rate: rate,
          amount: count * rate,
          buyer: buyer,
          paymentMethod: payment,
          notes: h.name,
        ).toMap(),
      );
}

class StockRepository {
  StockRepository(this._db);
  final AppDatabase _db;

  Future<List<StockMove>> all() async {
    final rows = await _db.db.query('stock_moves', where: _live, orderBy: 'date DESC, createdAt DESC');
    return rows.map(StockMove.fromMap).toList();
  }

  Future<void> save(StockMove m) => _db.save('stock_moves', m.toMap());

  Future<void> delete(String id) => _db.softDelete('stock_moves', id);
}
