// Unit tests for the pure logic: Bangla formatting and batch calculations.
// Run with: flutter test
//
// (Named widget_test.dart on purpose, so `flutter create .` does not
// generate its default counter-app test here.)

import 'package:flutter_test/flutter_test.dart';
import 'package:khamarikhata/core/bn.dart';
import 'package:khamarikhata/core/calc.dart';
import 'package:khamarikhata/core/domain.dart';
import 'package:khamarikhata/data/models/models.dart';

void main() {
  group('Bangla formatting', () {
    test('digits both ways', () {
      expect(bnDigits('2026'), '২০২৬');
      expect(toAsciiDigits('১২৩.৫'), '123.5');
    });

    test('Indian grouping', () {
      expect(bnNum(233650), '২,৩৩,৬৫০');
      expect(bnNum(1234567), '১২,৩৪,৫৬৭');
      expect(bnNum(999), '৯৯৯');
      expect(bnNum(1.40, decimals: 2), '১.৪০');
      expect(bnNum(1.5), '১.৫');
    });

    test('money with sign', () {
      expect(bnTaka(385400), '৳৩,৮৫,৪০০');
      expect(bnTaka(-114850, signed: true), '−৳১,১৪,৮৫০');
      expect(bnTaka(218600, signed: true), '+৳২,১৮,৬০০');
      expect(bnTaka(0, signed: true), '৳০');
    });

    test('parse user input', () {
      expect(parseBnNum('১,৬৫০'), 1650);
      expect(parseBnNum(' 3.5 '), 3.5);
      expect(parseBnNum(''), isNull);
      expect(parseBnInt('৪২'), 42);
    });

    test('dates', () {
      final d = DateTime(2026, 12, 29);
      expect(bnDate(d), '২৯ ডিসেম্বর ২০২৬');
      expect(bnDateShort(d), '২৯ ডিসে');
      expect(bnDayHeader(d, now: d), 'আজ, মঙ্গলবার ২৯ ডিসেম্বর');
      expect(dbDate(d), '2026-12-29');
      expect(parseDbDate('2026-12-29'), d);
    });

    test('age', () {
      expect(bnAge(29), '২৯ দিন');
      expect(bnAge(287), '৪১ সপ্তাহ');
      expect(bnAgeDetail(29), '৪ সপ্তাহ ১ দিন');
    });
  });

  group('Batch calculations', () {
    final today = DateTime(2026, 12, 29);
    final batch = Batch(
      id: 'b1',
      name: 'ব্রয়লার ব্যাচ-৫',
      birdType: BirdType.broiler,
      businessMode: BusinessMode.own,
      startDate: DateTime(2026, 12, 1),
      initialCount: 1000,
      bonusCount: 20,
      chickPrice: 52,
    );

    DailyLog log(int day, {int deaths = 0, double feed = 0, double? weight}) => DailyLog(
          id: 'l$day',
          batchId: 'b1',
          date: DateTime(2026, 12, day),
          deaths: deaths,
          feedKg: feed,
          avgWeightG: weight,
        );

    final stats = computeBatchStats(
      batch: batch,
      today: today,
      logs: [
        log(27, deaths: 2, feed: 138),
        log(28, feed: 140, weight: 1750),
        log(29, deaths: 1, feed: 105),
      ],
      expenses: [
        Expense(id: 'e1', batchId: 'b1', date: DateTime(2026, 12, 1), category: ExpenseCategory.chicks, amount: 52000),
        Expense(id: 'e2', batchId: 'b1', date: DateTime(2026, 12, 2), category: ExpenseCategory.feed, amount: 16750, feedKg: 250),
      ],
      incomes: [
        Income(
          id: 'i1',
          batchId: 'b1',
          date: DateTime(2026, 12, 28),
          category: IncomeCategory.birds,
          birdCount: 200,
          weightKg: 360,
          rate: 165,
          amount: 59400,
        ),
      ],
    );

    test('birds and mortality', () {
      expect(stats.startingBirds, 1020);
      expect(stats.deaths, 3);
      expect(stats.birdsSold, 200);
      expect(stats.alive, 817);
      expect(stats.mortalityPct, closeTo(0.294, 0.001));
    });

    test('money', () {
      expect(stats.ownCost, 68750);
      expect(stats.income, 59400);
      expect(stats.profit, -9350);
    });

    test('FCR uses sold weight plus live weight', () {
      // feed 383 kg; weight = 360 sold + 817 × 1.75 kg live
      expect(stats.fcr, closeTo(383 / (360 + 817 * 1.75), 1e-9));
    });

    test('today and age', () {
      expect(stats.todayLog?.id, 'l29');
      expect(batch.ageDays(today), 29);
    });

    test('contract: company-supplied items are not own cost', () {
      final contract = Batch(
        id: 'c1',
        name: 'সোনালি ব্যাচ-৩',
        birdType: BirdType.sonali,
        businessMode: BusinessMode.contract,
        companyName: 'আলফা ফিডস',
        startDate: DateTime(2026, 12, 16),
        initialCount: 800,
      );
      final s = computeBatchStats(
        batch: contract,
        today: today,
        logs: const [],
        expenses: [
          Expense(
              id: 'x1',
              batchId: 'c1',
              date: DateTime(2026, 12, 16),
              category: ExpenseCategory.feed,
              amount: 26800,
              feedKg: 400,
              isCompanySupplied: true),
          Expense(id: 'x2', batchId: 'c1', date: DateTime(2026, 12, 20), category: ExpenseCategory.labour, amount: 4000),
        ],
        incomes: [
          Income(id: 'p1', batchId: 'c1', date: today, category: IncomeCategory.companyPayment, amount: 20000),
        ],
      );
      expect(s.ownCost, 4000);
      expect(s.companyCost, 26800);
      expect(s.companyFeedKg, 400);
      expect(s.profit, 16000);
    });

    test('layer stage', () {
      expect(layerStage(20), LayerStage.brooding);
      expect(layerStage(70), LayerStage.growing);
      expect(layerStage(287), LayerStage.laying);
    });
  });
}
