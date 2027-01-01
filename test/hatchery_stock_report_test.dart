import 'package:flutter_test/flutter_test.dart';
import 'package:khamarikhata/core/calc.dart';
import 'package:khamarikhata/core/domain.dart';
import 'package:khamarikhata/core/reports.dart';
import 'package:khamarikhata/data/models/models.dart';
import 'package:khamarikhata/widgets/charts.dart';

HatchBatch hatch({
  int eggs = 180,
  DateTime? set,
  int? infertile,
  int? dead,
  int? hatched,
  bool own = false,
  String? source,
}) =>
    HatchBatch(
      id: 'h1',
      name: 'হ্যাচ-১',
      species: HatchSpecies.chicken,
      incubationDays: 21,
      ownEggs: own,
      sourceBatchId: source,
      eggCount: eggs,
      setDate: set ?? DateTime(2026, 11, 15),
      candle1Date: infertile == null ? null : DateTime(2026, 11, 22),
      infertile: infertile,
      candle2Date: dead == null ? null : DateTime(2026, 11, 29),
      deadEmbryo: dead,
      hatchDate: hatched == null ? null : DateTime(2026, 12, 6),
      hatched: hatched,
    );

Expense expense(String id, ExpenseCategory c, double amount,
        {String? batchId, String? hatchId, bool company = false, double? feedKg, String? feedType, DateTime? date}) =>
    Expense(
      id: id,
      batchId: batchId,
      hatchBatchId: hatchId,
      date: date ?? DateTime(2026, 12, 10),
      category: c,
      amount: amount,
      isCompanySupplied: company,
      feedKg: feedKg,
      feedType: feedType,
    );

final layerFeed = feedTypes[3];
final growerFeed = feedTypes[1];

void main() {
  group('Hatch batch', () {
    test('schedule from the setting date', () {
      final h = hatch();
      expect(h.candle1Due, DateTime(2026, 11, 22));
      expect(h.candle2Due, DateTime(2026, 11, 29));
      expect(h.expectedHatch, DateTime(2026, 12, 6));
      expect(h.nextStep, HatchStep.candle1);
    });

    test('rates match the design example (180 → 160 → 150 → 138)', () {
      final h = hatch(infertile: 20, dead: 10, hatched: 138);
      expect(h.fertile, 160);
      expect(h.aliveEmbryos, 150);
      expect(h.fertilityPct, closeTo(88.9, 0.05));
      expect(h.hatchPct, closeTo(76.7, 0.05));
      expect(h.hatchOfFertilePct, closeTo(86.25, 0.01)); // shown as ৮৬.৩%
      expect(h.isDone, isTrue);
      expect(h.eggsInIncubator, 0);
    });

    test('eggs in the incubator drop after each candling', () {
      expect(hatch().eggsInIncubator, 180);
      expect(hatch(infertile: 20).eggsInIncubator, 160);
      expect(hatch(infertile: 20, dead: 10).eggsInIncubator, 150);
    });

    test('round-trips through the database map', () {
      final h = hatch(infertile: 20, own: true, source: 'b1');
      final back = HatchBatch.fromMap({...h.toMap(), 'createdAt': 1});
      expect(back.ownEggs, isTrue);
      expect(back.sourceBatchId, 'b1');
      expect(back.infertile, 20);
      expect(back.candle1Date, DateTime(2026, 11, 22));
      expect(back.hatchDate, isNull);
    });
  });

  test('hatch stats: cost per chick and chicks left', () {
    final h = hatch(infertile: 20, dead: 10, hatched: 138);
    final batch = Batch(
      id: 'b2',
      name: 'দেশি ব্যাচ-২',
      birdType: BirdType.deshi,
      businessMode: BusinessMode.own,
      startDate: DateTime(2026, 12, 6),
      initialCount: 54,
      sourceHatchBatchId: 'h1',
    );
    final stats = computeHatchStats(
      hatches: [h],
      expenses: [
        expense('e1', ExpenseCategory.eggPurchase, 2700, hatchId: 'h1'),
        expense('e2', ExpenseCategory.electricity, 600, hatchId: 'h1'),
        // The new batch's chick cost is not a hatch cost.
        expense('e3', ExpenseCategory.chicks, 1290, hatchId: 'h1', batchId: 'b2'),
      ],
      incomes: [
        Income(
            id: 'i1',
            hatchBatchId: 'h1',
            date: DateTime(2026, 12, 8),
            category: IncomeCategory.chicks,
            quantity: 80,
            amount: 3600),
      ],
      batches: [batch],
    ).single;
    expect(stats.totalCost, 3300);
    expect(stats.costPerChick, closeTo(23.9, 0.05));
    expect(stats.sold, 80);
    expect(stats.transferred, 54);
    expect(stats.remaining, 4);
  });

  test('chicks moved from own hatchery are not farm spending', () {
    final transfer = expense('e', ExpenseCategory.chicks, 1000, hatchId: 'h1', batchId: 'b2');
    expect(transfer.isInternalTransfer, isTrue);
    expect(countsAsSpending(transfer), isFalse);
    expect(countsAsSpending(expense('x', ExpenseCategory.feed, 500, company: true)), isFalse);
    expect(countsAsSpending(expense('y', ExpenseCategory.feed, 500)), isTrue);
  });

  test('egg stock breakdown', () {
    final s = computeEggStock(
      logs: [
        DailyLog(id: 'l1', batchId: 'b1', date: DateTime(2026, 12, 27), eggsCollected: 1000, eggsBroken: 20),
        DailyLog(id: 'l2', batchId: 'b1', date: DateTime(2026, 12, 28), eggsCollected: 1000, eggsBroken: 10),
        DailyLog(id: 'l3', batchId: 'b9', date: DateTime(2026, 12, 28), eggsCollected: 300),
      ],
      incomes: [
        Income(id: 'i', batchId: 'b1', date: DateTime(2026, 12, 28), category: IncomeCategory.eggs, pieces: 1500, amount: 15000),
      ],
      hatches: [hatch(eggs: 120, own: true, source: 'b1')],
      moves: [
        StockMove(id: 'm1', kind: StockKind.egg, date: DateTime(2026, 12, 28), quantity: -30, reason: StockReason.ownUse, batchId: 'b1'),
        StockMove(id: 'm2', kind: StockKind.egg, date: DateTime(2026, 12, 29), quantity: 5, reason: StockReason.adjust, batchId: 'b1'),
      ],
      batchId: 'b1',
    );
    expect(s.collected, 2000);
    expect(s.broken, 30);
    expect(s.sold, 1500);
    expect(s.toHatchery, 120);
    expect(s.ownUse, 30);
    expect(s.adjusted, 5);
    expect(s.stock, 325);
    expect(s.trays, 10);
    expect(s.hali, 81);
    expect(s.lines.first.date, DateTime(2026, 12, 29));
  });

  test('feed stock by type and days left', () {
    final today = DateTime(2026, 12, 29);
    final s = computeFeedStock(
      today: today,
      expenses: [
        expense('f1', ExpenseCategory.feed, 16000, feedKg: 500, feedType: layerFeed, date: DateTime(2026, 12, 20)),
        expense('f2', ExpenseCategory.feed, 0, feedKg: 200, feedType: growerFeed, company: true, date: DateTime(2026, 12, 22)),
      ],
      logs: [
        for (var d = 0; d < 4; d++)
          DailyLog(id: 'l$d', batchId: 'b1', date: today.subtract(Duration(days: d)), feedKg: 50, feedType: layerFeed),
        DailyLog(id: 'g', batchId: 'b3', date: today, feedKg: 40, feedType: growerFeed),
      ],
      moves: [
        StockMove(id: 'm', kind: StockKind.feed, date: today, quantity: -10, reason: StockReason.damaged, feedType: layerFeed),
      ],
    );
    expect(s.stockKg, 500 + 200 - 200 - 40 - 10);
    final layer = s.types.firstWhere((t) => t.type == layerFeed);
    expect(layer.stockKg, 290);
    // 4 days with entries: (200 + 40) / 4 = 60 kg a day overall.
    expect(s.avgDailyKg, 60);
    expect(layer.avgDailyKg, 50);
    expect(layer.daysLeft, closeTo(5.8, 0.01));
    final grower = s.types.firstWhere((t) => t.type == growerFeed);
    expect(grower.company, isTrue);
    expect(s.types.first.type, growerFeed, reason: 'usual order: starter, grower, finisher, layer');
  });

  group('Monthly report', () {
    test('six months ending with the chosen month, spending rules applied', () {
      final months = monthlyFigures(
        lastMonth: DateTime(2026, 12),
        expenses: [
          expense('a', ExpenseCategory.feed, 1000, date: DateTime(2026, 12, 3)),
          expense('b', ExpenseCategory.vaccine, 200, date: DateTime(2026, 12, 4)),
          expense('c', ExpenseCategory.feed, 999, company: true, date: DateTime(2026, 12, 4)),
          expense('d', ExpenseCategory.labour, 300, date: DateTime(2026, 7, 1)),
          expense('old', ExpenseCategory.feed, 5000, date: DateTime(2026, 6, 30)),
        ],
        incomes: [
          Income(id: 'i', date: DateTime(2026, 12, 5), category: IncomeCategory.eggs, amount: 2000),
        ],
      );
      expect(months.length, 6);
      expect(months.first.month, 7);
      expect(months.last.month, 12);
      final dec = months.last;
      expect(dec.expense, 1200);
      expect(dec.income, 2000);
      expect(dec.profit, 800);
      expect(dec.byExpense[ExpenseGroup.medicine], 200);
      expect(dec.expenseGroups.first.key, ExpenseGroup.feed);
      expect(months.first.profit, -300);
    });

    test('months roll back across the year end', () {
      final m = monthlyFigures(lastMonth: DateTime(2027, 2), expenses: const [], incomes: const []);
      expect([for (final f in m) f.month], [9, 10, 11, 12, 1, 2]);
      expect(m.first.year, 2026);
    });
  });

  test('chart axis rounds up to a tidy number', () {
    expect(niceTop(0), 1);
    expect(niceTop(385.4), 500);
    expect(niceTop(93), 100);
    expect(niceTop(220), 250);
  });

  test('bar chart grid steps are round numbers', () {
    expect(niceStep(7.1), 2); // 0, 2, 4, 6, 8 (not 2.5 / 7.5)
    expect(niceSteps(7.1, 2), 4);
    expect(niceStep(10), 2); // 0 … 10 in 5 steps
    expect(niceSteps(10, 2), 5);
    expect(niceStep(3.2), 1);
    expect(niceStep(0.9), closeTo(0.2, 1e-9));
    expect(niceStep(38), 10);
    expect(niceSteps(38, 10), 4);
    expect(niceStep(0), 0.25);
  });
}
