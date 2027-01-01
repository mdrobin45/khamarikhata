/// Vaccine helpers. The app has no built-in schedule: the farmer adds each
/// vaccine and medicine on their vet's advice.
library;

/// Ways a vaccine or medicine is given.
const vaccineMethods = ['চোখে', 'পানিতে', 'ইনজেকশন', 'ডানায়', 'হ্যাচারিতে'];

/// Due date for a dose at [dayOfAge], for a batch that started on
/// [startDate] with birds aged [startAgeDays].
DateTime vaccineDueDate(DateTime startDate, int startAgeDays, int dayOfAge) {
  final start = DateTime(startDate.year, startDate.month, startDate.day);
  return start.add(Duration(days: dayOfAge - startAgeDays));
}
