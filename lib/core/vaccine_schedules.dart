/// Default vaccine schedules, created automatically when a batch is opened.
///
/// ⚠️ These are general guidance compiled for development, not veterinary
/// advice. Before release, have a veterinarian or the Upazila Livestock
/// Office check every entry (see PROJECT_PLAN.md section ১১). The app tells
/// users to follow their local vet, and every entry can be edited or removed.
library;

import 'domain.dart';

/// Ways a vaccine or medicine is given.
const vaccineMethods = ['চোখে', 'পানিতে', 'ইনজেকশন', 'ডানায়', 'হ্যাচারিতে'];

class VaccineTemplate {
  const VaccineTemplate(this.dayOfAge, this.name, this.disease, this.method);

  /// Bird age in days when the dose is due (day 1 = day of hatch).
  final int dayOfAge;
  final String name;
  final String disease;
  final String method;
}

const _bcrdv = 'বিসিআরডিভি';
const _ndIb = 'রানীক্ষেত + ব্রংকাইটিস';
const _ibd = 'গামবোরো (আইবিডি)';

const Map<BirdType, List<VaccineTemplate>> defaultVaccineSchedules = {
  BirdType.broiler: [
    VaccineTemplate(4, _bcrdv, _ndIb, 'চোখে'),
    VaccineTemplate(10, _ibd, 'গামবোরো', 'পানিতে'),
    VaccineTemplate(18, 'গামবোরো বুস্টার', 'গামবোরো', 'পানিতে'),
    VaccineTemplate(21, 'বিসিআরডিভি বুস্টার', _ndIb, 'চোখে'),
  ],
  BirdType.sonali: [
    VaccineTemplate(1, 'মারেক্স', 'মারেক্স রোগ', 'হ্যাচারিতে'),
    VaccineTemplate(4, _bcrdv, _ndIb, 'চোখে'),
    VaccineTemplate(14, _ibd, 'গামবোরো', 'পানিতে'),
    VaccineTemplate(21, 'বিসিআরডিভি বুস্টার', _ndIb, 'চোখে'),
    VaccineTemplate(24, 'গামবোরো বুস্টার', 'গামবোরো', 'পানিতে'),
    VaccineTemplate(35, 'ফাউল পক্স', 'বসন্ত', 'ডানায়'),
    VaccineTemplate(60, 'আরডিভি', 'রানীক্ষেত', 'ইনজেকশন'),
  ],
  BirdType.layer: [
    VaccineTemplate(1, 'মারেক্স', 'মারেক্স রোগ', 'হ্যাচারিতে'),
    VaccineTemplate(4, _bcrdv, _ndIb, 'চোখে'),
    VaccineTemplate(10, _ibd, 'গামবোরো', 'পানিতে'),
    VaccineTemplate(18, 'গামবোরো বুস্টার', 'গামবোরো', 'পানিতে'),
    VaccineTemplate(22, 'বিসিআরডিভি বুস্টার', _ndIb, 'চোখে'),
    VaccineTemplate(35, 'ফাউল পক্স', 'বসন্ত', 'ডানায়'),
    VaccineTemplate(60, 'আরডিভি', 'রানীক্ষেত', 'ইনজেকশন'),
    VaccineTemplate(75, 'ফাউল কলেরা', 'কলেরা', 'ইনজেকশন'),
    VaccineTemplate(100, 'আরডিভি বুস্টার', 'রানীক্ষেত', 'ইনজেকশন'),
    VaccineTemplate(120, 'ইডিএস', 'ডিম কম পাড়া রোগ', 'ইনজেকশন'),
  ],
  BirdType.deshi: [
    VaccineTemplate(7, _bcrdv, _ndIb, 'চোখে'),
    VaccineTemplate(14, _ibd, 'গামবোরো', 'পানিতে'),
    VaccineTemplate(21, 'বিসিআরডিভি বুস্টার', _ndIb, 'চোখে'),
    VaccineTemplate(28, 'গামবোরো বুস্টার', 'গামবোরো', 'পানিতে'),
    VaccineTemplate(35, 'ফাউল পক্স', 'বসন্ত', 'ডানায়'),
    VaccineTemplate(60, 'আরডিভি', 'রানীক্ষেত', 'ইনজেকশন'),
  ],
  BirdType.duck: [
    VaccineTemplate(21, 'ডাক প্লেগ', 'ডাক প্লেগ', 'ইনজেকশন'),
    VaccineTemplate(36, 'ডাক প্লেগ বুস্টার', 'ডাক প্লেগ', 'ইনজেকশন'),
    VaccineTemplate(45, 'ডাক কলেরা', 'কলেরা', 'ইনজেকশন'),
    VaccineTemplate(60, 'ডাক কলেরা বুস্টার', 'কলেরা', 'ইনজেকশন'),
  ],
  BirdType.turkey: [
    VaccineTemplate(7, _bcrdv, _ndIb, 'চোখে'),
    VaccineTemplate(28, 'বিসিআরডিভি বুস্টার', _ndIb, 'চোখে'),
    VaccineTemplate(42, 'ফাউল পক্স', 'বসন্ত', 'ডানায়'),
    VaccineTemplate(60, 'আরডিভি', 'রানীক্ষেত', 'ইনজেকশন'),
  ],
  // Quail: no default; add on a vet's advice.
  BirdType.quail: [],
};

/// Due date for a dose at [dayOfAge], for a batch that started on
/// [startDate] with birds aged [startAgeDays].
DateTime vaccineDueDate(DateTime startDate, int startAgeDays, int dayOfAge) {
  final start = DateTime(startDate.year, startDate.month, startDate.day);
  return start.add(Duration(days: dayOfAge - startAgeDays));
}
