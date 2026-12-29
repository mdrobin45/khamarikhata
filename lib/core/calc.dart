/// Batch calculations: live birds, mortality, FCR, egg production, profit.
/// Pure functions, no database access, so they are easy to unit test.
library;

import '../data/models/models.dart';
import 'bn.dart';
import 'domain.dart';

class BatchStats {
  BatchStats({
    required this.batch,
    required this.startingBirds,
    required this.deaths,
    required this.culls,
    required this.birdsSold,
    required this.weightSoldKg,
    required this.feedKg,
    required this.companyFeedKg,
    required this.ownCost,
    required this.companyCost,
    required this.income,
    required this.eggsCollected,
    required this.eggsBroken,
    required this.eggsSold,
    this.eggsToHatchery = 0,
    required this.latestAvgWeightG,
    required this.todayLog,
    required this.lastLogDate,
    required this.todayEggs,
  });

  final Batch batch;
  final int startingBirds;
  final int deaths;
  final int culls;
  final int birdsSold;
  final double weightSoldKg;

  /// All feed fed (kg), from daily logs.
  final double feedKg;

  /// Feed delivered by the contract company (kg).
  final double companyFeedKg;

  /// Costs paid by the farmer (excludes company-supplied items).
  final double ownCost;

  /// Value of items supplied by the company, when recorded (optional).
  final double companyCost;
  final double income;
  final int eggsCollected;
  final int eggsBroken;
  final int eggsSold;

  /// Eggs from this batch set in the farm's own incubator.
  final int eggsToHatchery;
  final double? latestAvgWeightG;
  final DailyLog? todayLog;
  final DateTime? lastLogDate;
  final int todayEggs;

  int get alive {
    final a = startingBirds - deaths - culls - birdsSold;
    return a < 0 ? 0 : a;
  }

  double get mortalityPct => startingBirds == 0 ? 0 : deaths * 100 / startingBirds;

  double get survivalPct => startingBirds == 0 ? 0 : alive * 100 / startingBirds;

  /// Profit = income − own cost. For contract batches the income is the
  /// company's payment, so this is the farmer's own profit.
  double get profit => income - ownCost;

  int get goodEggs => eggsCollected - eggsBroken;

  /// Eggs from this batch still in stock.
  int get eggStock => goodEggs - eggsSold - eggsToHatchery;

  /// Estimated live weight still in the shed (kg), from the latest weighing.
  double get liveWeightKg =>
      latestAvgWeightG == null ? 0 : alive * latestAvgWeightG! / 1000;

  /// FCR = feed (kg) ÷ total live weight produced (sold + still in shed).
  double? get fcr {
    final w = weightSoldKg + liveWeightKg;
    if (w <= 0 || feedKg <= 0) return null;
    return feedKg / w;
  }

  /// Today's egg production % (eggs today ÷ live hens × 100).
  double? get eggProductionPct {
    if (todayLog == null || alive == 0) return null;
    return todayLog!.eggsCollected * 100 / alive;
  }

  /// Days since the last daily entry. 0 = entered today.
  int? get daysSinceEntry {
    if (lastLogDate == null) return null;
    return dateOnly(DateTime.now()).difference(dateOnly(lastLogDate!)).inDays;
  }

  /// True when yesterday or today has no entry yet for an active batch.
  bool get entryMissing {
    if (!batch.isActive) return false;
    final d = daysSinceEntry;
    if (d == null) {
      // No entry at all: missing once the batch is at least a day old.
      return dateOnly(DateTime.now()).difference(dateOnly(batch.startDate)).inDays >= 1;
    }
    return d >= 2;
  }

  /// Cost per bird started.
  double get costPerBird => startingBirds == 0 ? 0 : ownCost / startingBirds;

  /// Cost per kg sold.
  double? get costPerKg => weightSoldKg <= 0 ? null : ownCost / weightSoldKg;

  /// Average feed per bird per day in grams (layers: "খাবার/পাখি/দিন").
  double? feedPerBirdPerDayG(int days) {
    if (days <= 0 || alive <= 0) return null;
    return feedKg * 1000 / days / alive;
  }

  double? get costPerEgg => goodEggs <= 0 ? null : ownCost / goodEggs;
}

BatchStats computeBatchStats({
  required Batch batch,
  required List<DailyLog> logs,
  required List<Expense> expenses,
  required List<Income> incomes,
  int eggsToHatchery = 0,
  DateTime? today,
}) {
  final now = dateOnly(today ?? DateTime.now());
  var deaths = 0, culls = 0, eggs = 0, broken = 0;
  var feed = 0.0;
  double? latestW;
  DateTime? latestWDate;
  DateTime? lastLog;
  DailyLog? todayLog;

  for (final l in logs) {
    deaths += l.deaths;
    culls += l.culls;
    feed += l.feedKg;
    eggs += l.eggsCollected;
    broken += l.eggsBroken;
    if (l.avgWeightG != null && (latestWDate == null || l.date.isAfter(latestWDate))) {
      latestW = l.avgWeightG;
      latestWDate = l.date;
    }
    if (lastLog == null || l.date.isAfter(lastLog)) lastLog = l.date;
    if (isSameDay(l.date, now)) todayLog = l;
  }

  var ownCost = 0.0, companyCost = 0.0, companyFeed = 0.0;
  for (final e in expenses) {
    if (e.isCompanySupplied) {
      companyCost += e.amount;
      companyFeed += e.feedKg ?? 0;
    } else {
      ownCost += e.amount;
    }
  }

  var income = 0.0, sold = 0, eggsSold = 0;
  var weightSold = 0.0;
  for (final i in incomes) {
    income += i.amount;
    if (i.category.removesBirds) {
      sold += i.birdCount ?? 0;
      weightSold += i.weightKg ?? 0;
    }
    if (i.category == IncomeCategory.eggs) eggsSold += i.pieces ?? 0;
  }

  return BatchStats(
    batch: batch,
    startingBirds: batch.startingBirds,
    deaths: deaths,
    culls: culls,
    birdsSold: sold,
    weightSoldKg: weightSold,
    feedKg: feed,
    companyFeedKg: companyFeed,
    ownCost: ownCost,
    companyCost: companyCost,
    income: income,
    eggsCollected: eggs,
    eggsBroken: broken,
    eggsSold: eggsSold,
    eggsToHatchery: eggsToHatchery,
    latestAvgWeightG: latestW,
    todayLog: todayLog,
    lastLogDate: lastLog,
    todayEggs: todayLog?.eggsCollected ?? 0,
  );
}

/// Status tag shown on batch cards: চলমান / বিক্রি চলছে / ডিম পাড়ছে / বন্ধ.
({String text, String tone}) batchStatusTag(BatchStats s) {
  final b = s.batch;
  if (!b.isActive) return (text: 'বন্ধ', tone: 'grey');
  if (s.entryMissing) return (text: 'এন্ট্রি বাকি', tone: 'red');
  if (s.birdsSold > 0) return (text: 'বিক্রি চলছে', tone: 'yellow');
  if (b.birdType.eggs && s.eggsCollected > 0) return (text: 'ডিম পাড়ছে', tone: 'green');
  return (text: 'চলমান', tone: 'green');
}

/// Layer life stage from age in weeks.
enum LayerStage { brooding, growing, laying }

LayerStage layerStage(int ageDays) {
  final w = ageDays ~/ 7;
  if (w < 7) return LayerStage.brooding;
  if (w < 18) return LayerStage.growing;
  return LayerStage.laying;
}

/// Money and chick counts for one hatch batch.
class HatchStats {
  HatchStats({
    required this.hatch,
    required this.costs,
    required this.chickSales,
    required this.transfers,
  });

  final HatchBatch hatch;

  /// Hatchery expenses (egg purchase, electricity…).
  final List<Expense> costs;

  /// Chick sales.
  final List<Income> chickSales;

  /// Batches started with chicks from this hatch.
  final List<Batch> transfers;

  double get totalCost => costs.fold(0.0, (s, e) => s + e.amount);
  double get income => chickSales.fold(0.0, (s, i) => s + i.amount);
  int get sold => chickSales.fold(0, (s, i) => s + (i.quantity ?? 0).round());
  int get transferred => transfers.fold(0, (s, b) => s + b.initialCount);

  /// Hatched chicks not yet sold or moved to a batch (includes weak ones).
  int get remaining {
    final r = (hatch.hatched ?? 0) - sold - transferred;
    return r < 0 ? 0 : r;
  }

  double? get costPerChick {
    final h = hatch.hatched;
    return h == null || h == 0 ? null : totalCost / h;
  }
}

/// Stats for every hatch batch from flat lists.
List<HatchStats> computeHatchStats({
  required List<HatchBatch> hatches,
  required List<Expense> expenses,
  required List<Income> incomes,
  required List<Batch> batches,
}) =>
    [
      for (final h in hatches)
        HatchStats(
          hatch: h,
          costs: expenses.where((e) => e.hatchBatchId == h.id && e.batchId == null).toList(),
          chickSales: incomes.where((i) => i.hatchBatchId == h.id).toList(),
          transfers: batches.where((b) => b.sourceHatchBatchId == h.id).toList(),
        ),
    ];

// ---------------------------------------------------------------------------
// Egg and feed stock
// ---------------------------------------------------------------------------

enum StockLineType { collect, sale, ownUse, damaged, hatchery, adjust, purchase, company, feeding }

/// One movement in a stock history list. [qty] is signed (pieces or kg).
class StockLine {
  const StockLine({
    required this.type,
    required this.date,
    required this.qty,
    this.title,
    this.batchId,
    this.batchCount = 0,
    this.detail,
    this.moveId,
    this.createdAt = 0,
  });
  final StockLineType type;
  final DateTime date;
  final double qty;

  /// Overrides the default title for the type.
  final String? title;
  final String? batchId;

  /// Feeding lines: how many batches were fed that day.
  final int batchCount;

  /// Buyer, supplier, amount…
  final String? detail;

  /// Set for manual moves, so they can be deleted.
  final String? moveId;
  final int createdAt;
}

int _byNewest(StockLine a, StockLine b) {
  final d = b.date.compareTo(a.date);
  return d != 0 ? d : b.createdAt.compareTo(a.createdAt);
}

class EggStockSummary {
  const EggStockSummary({
    required this.collected,
    required this.broken,
    required this.sold,
    required this.ownUse,
    required this.toHatchery,
    required this.adjusted,
    required this.lines,
  });

  /// All eggs collected (including broken ones).
  final int collected;

  /// Broken at collection plus "damaged" corrections.
  final int broken;
  final int sold;
  final int ownUse;
  final int toHatchery;

  /// Net of "সমন্বয়" corrections (can be negative).
  final int adjusted;
  final List<StockLine> lines;

  int get stock => collected - broken - sold - ownUse - toHatchery + adjusted;
  int get trays => stock <= 0 ? 0 : stock ~/ EggUnit.tray.pieces;
  int get hali => stock <= 0 ? 0 : stock ~/ EggUnit.hali.pieces;
}

EggStockSummary computeEggStock({
  required List<DailyLog> logs,
  required List<Income> incomes,
  required List<HatchBatch> hatches,
  required List<StockMove> moves,
  String? batchId,
}) {
  bool mine(String? id) => batchId == null || id == batchId;
  final lines = <StockLine>[];
  var collected = 0, broken = 0, sold = 0, ownUse = 0, toHatchery = 0, adjusted = 0;

  for (final l in logs.where((l) => mine(l.batchId))) {
    collected += l.eggsCollected;
    broken += l.eggsBroken;
    if (l.goodEggs > 0) {
      lines.add(StockLine(
          type: StockLineType.collect, date: l.date, qty: l.goodEggs.toDouble(), batchId: l.batchId));
    }
  }
  for (final i in incomes.where((i) => i.category == IncomeCategory.eggs && mine(i.batchId))) {
    final p = i.pieces ?? 0;
    sold += p;
    lines.add(StockLine(
      type: StockLineType.sale,
      date: i.date,
      qty: -p.toDouble(),
      title: i.quantity != null && i.unit != null ? 'বিক্রি: ${bnNum(i.quantity)} ${i.unit}' : null,
      batchId: i.batchId,
      detail: i.buyer,
      createdAt: i.createdAt ?? 0,
    ));
  }
  for (final h in hatches.where((h) => h.ownEggs && h.sourceBatchId != null && mine(h.sourceBatchId))) {
    toHatchery += h.eggCount;
    lines.add(StockLine(
      type: StockLineType.hatchery,
      date: h.setDate,
      qty: -h.eggCount.toDouble(),
      batchId: h.sourceBatchId,
      detail: h.name,
      createdAt: h.createdAt ?? 0,
    ));
  }
  for (final m in moves.where((m) => m.kind == StockKind.egg && mine(m.batchId))) {
    final q = m.quantity.round();
    switch (m.reason) {
      case StockReason.ownUse:
        ownUse += -q;
      case StockReason.damaged:
        broken += -q;
      case StockReason.adjust:
        adjusted += q;
    }
    lines.add(StockLine(
      type: switch (m.reason) {
        StockReason.ownUse => StockLineType.ownUse,
        StockReason.damaged => StockLineType.damaged,
        StockReason.adjust => StockLineType.adjust,
      },
      date: m.date,
      qty: q.toDouble(),
      batchId: m.batchId,
      detail: m.notes,
      moveId: m.id,
      createdAt: m.createdAt ?? 0,
    ));
  }
  lines.sort(_byNewest);
  return EggStockSummary(
    collected: collected,
    broken: broken,
    sold: sold,
    ownUse: ownUse,
    toHatchery: toHatchery,
    adjusted: adjusted,
    lines: lines,
  );
}

/// Stock of one feed type (null type = purchases or feeding without a type).
class FeedTypeStock {
  FeedTypeStock({required this.type});
  final String? type;
  double inKg = 0;
  double outKg = 0;
  double last7Kg = 0;
  bool company = false;
  final Set<String> recentBatchIds = {};

  /// Days with feeding entries in the last week (the averaging window).
  int days = 1;

  double get stockKg => inKg - outKg;
  double get avgDailyKg => last7Kg / days;
  double? get daysLeft => avgDailyKg <= 0 ? null : stockKg / avgDailyKg;
}

class FeedStockSummary {
  const FeedStockSummary({required this.types, required this.avgDailyKg, required this.lines});
  final List<FeedTypeStock> types;

  /// Average feed used per day over the days with entries in the last week.
  final double avgDailyKg;
  final List<StockLine> lines;

  double get stockKg => types.fold(0.0, (s, t) => s + t.stockKg);
  double? get daysLeft => avgDailyKg <= 0 ? null : stockKg / avgDailyKg;
}

FeedStockSummary computeFeedStock({
  required List<DailyLog> logs,
  required List<Expense> expenses,
  required List<StockMove> moves,
  DateTime? today,
}) {
  final t = dateOnly(today ?? DateTime.now());
  final weekStart = t.subtract(const Duration(days: 6));
  final byType = <String?, FeedTypeStock>{};
  FeedTypeStock of(String? type) => byType.putIfAbsent(type, () => FeedTypeStock(type: type));
  final lines = <StockLine>[];

  for (final e in expenses.where((e) => (e.feedKg ?? 0) != 0)) {
    final s = of(e.feedType)..inKg += e.feedKg!;
    if (e.isCompanySupplied) s.company = true;
    final bags = e.quantity;
    final what = [if (bags != null) '${bnNum(bags)} বস্তা', if (e.feedType != null) e.feedType!].join(' ');
    lines.add(StockLine(
      type: e.isCompanySupplied ? StockLineType.company : StockLineType.purchase,
      date: e.date,
      qty: e.feedKg!,
      title: e.isCompanySupplied ? 'কোম্পানি থেকে: $what' : 'কেনা: $what',
      batchId: e.batchId,
      detail: [if (e.supplier != null) e.supplier!, if (e.amount > 0) bnTaka(e.amount)].join(' · '),
      createdAt: e.createdAt ?? 0,
    ));
  }

  final fedByDay = <DateTime, (double, Set<String>)>{};
  final daysWithEntries = <DateTime>{};
  var weekKg = 0.0;
  for (final l in logs.where((l) => l.feedKg > 0)) {
    final s = of(l.feedType)..outKg += l.feedKg;
    final d = dateOnly(l.date);
    if (!d.isBefore(weekStart) && !d.isAfter(t)) {
      s.last7Kg += l.feedKg;
      s.recentBatchIds.add(l.batchId);
      weekKg += l.feedKg;
      daysWithEntries.add(d);
    }
    final prev = fedByDay[d] ?? (0.0, <String>{});
    fedByDay[d] = (prev.$1 + l.feedKg, {...prev.$2, l.batchId});
  }
  fedByDay.forEach((d, v) {
    lines.add(StockLine(type: StockLineType.feeding, date: d, qty: -v.$1, batchCount: v.$2.length));
  });

  for (final m in moves.where((m) => m.kind == StockKind.feed)) {
    of(m.feedType).inKg += m.quantity;
    lines.add(StockLine(
      type: m.reason == StockReason.damaged ? StockLineType.damaged : StockLineType.adjust,
      date: m.date,
      qty: m.quantity,
      title: m.feedType == null ? null : '${m.reason.label}: ${m.feedType}',
      detail: m.notes,
      moveId: m.id,
      createdAt: m.createdAt ?? 0,
    ));
  }
  lines.sort(_byNewest);
  for (final s in byType.values) {
    s.days = daysWithEntries.isEmpty ? 1 : daysWithEntries.length;
  }

  final types = byType.values.where((s) => s.inKg != 0 || s.outKg != 0).toList()
    ..sort((a, b) {
      // Named types in the usual order, untyped last.
      int rank(String? t) => t == null ? 99 : (feedTypes.contains(t) ? feedTypes.indexOf(t) : 50);
      return rank(a.type).compareTo(rank(b.type));
    });
  return FeedStockSummary(
    types: types,
    avgDailyKg: daysWithEntries.isEmpty ? 0 : weekKg / daysWithEntries.length,
    lines: lines,
  );
}
