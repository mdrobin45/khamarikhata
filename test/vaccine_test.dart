import 'package:flutter_test/flutter_test.dart';
import 'package:khamarikhata/core/domain.dart';
import 'package:khamarikhata/core/vaccine_schedules.dart';
import 'package:khamarikhata/data/models/models.dart';

void main() {
  group('Vaccine due dates', () {
    test('day-old chicks: day 4 dose is 3 days after start', () {
      expect(vaccineDueDate(DateTime(2026, 12, 16), 1, 4), DateTime(2026, 12, 19));
    });

    test('birds bought older shift the dates', () {
      // Arrived at 10 days old; a day-14 dose is 4 days later.
      expect(vaccineDueDate(DateTime(2026, 12, 16), 10, 14), DateTime(2026, 12, 20));
    });

    test('crosses month and year ends', () {
      expect(vaccineDueDate(DateTime(2026, 12, 16), 1, 24), DateTime(2027, 1, 8));
    });
  });

  group('Default schedules', () {
    test('every chicken type has a schedule, quail has none', () {
      for (final t in [BirdType.broiler, BirdType.layer, BirdType.sonali, BirdType.deshi]) {
        expect(defaultVaccineSchedules[t], isNotEmpty, reason: t.name);
      }
      expect(defaultVaccineSchedules[BirdType.quail], isEmpty);
    });

    test('doses are in age order and use known methods', () {
      defaultVaccineSchedules.forEach((type, list) {
        for (var i = 1; i < list.length; i++) {
          expect(list[i].dayOfAge, greaterThanOrEqualTo(list[i - 1].dayOfAge), reason: type.name);
        }
        for (final v in list) {
          expect(vaccineMethods, contains(v.method), reason: '${type.name} ${v.name}');
        }
      });
    });
  });

  group('Vaccination status', () {
    final today = DateTime(2026, 12, 29);
    Vaccination dose(DateTime due, [VaccineStatus s = VaccineStatus.pending]) => Vaccination(
          id: 'v',
          batchId: 'b',
          name: 'গামবোরো',
          dayOfAge: 14,
          dueDate: due,
          status: s,
        );

    test('due today', () {
      final v = dose(today);
      expect(v.isDue(today), isTrue);
      expect(v.isOverdue(today), isFalse);
    });

    test('overdue', () {
      final v = dose(DateTime(2026, 12, 27));
      expect(v.isDue(today), isTrue);
      expect(v.isOverdue(today), isTrue);
    });

    test('future and done doses are not due', () {
      expect(dose(DateTime(2027, 1, 5)).isDue(today), isFalse);
      expect(dose(DateTime(2026, 12, 20), VaccineStatus.done).isDue(today), isFalse);
    });

    test('round-trips through the database map', () {
      final v = dose(today).withStatus(VaccineStatus.done, givenDate: today, method: 'পানিতে');
      final back = Vaccination.fromMap({...v.toMap(), 'createdAt': 1});
      expect(back.status, VaccineStatus.done);
      expect(back.givenDate, today);
      expect(back.method, 'পানিতে');
    });
  });

  test('medication running window', () {
    final m = Medication(id: 'm', batchId: 'b', name: 'ভিটামিন-সি', startDate: DateTime(2026, 12, 21), days: 3);
    expect(m.endDate, DateTime(2026, 12, 23));
    expect(m.isRunning(DateTime(2026, 12, 23)), isTrue);
    expect(m.isRunning(DateTime(2026, 12, 24)), isFalse);
  });
}
