/// Bangla formatting helpers: digits, numbers, money (Indian grouping) and dates.
library;

const _bnDigits = ['০', '১', '২', '৩', '৪', '৫', '৬', '৭', '৮', '৯'];

const bnMonths = [
  'জানুয়ারি',
  'ফেব্রুয়ারি',
  'মার্চ',
  'এপ্রিল',
  'মে',
  'জুন',
  'জুলাই',
  'আগস্ট',
  'সেপ্টেম্বর',
  'অক্টোবর',
  'নভেম্বর',
  'ডিসেম্বর',
];

const bnMonthsShort = [
  'জানু',
  'ফেব্রু',
  'মার্চ',
  'এপ্রি',
  'মে',
  'জুন',
  'জুলা',
  'আগ',
  'সেপ্টে',
  'অক্টো',
  'নভে',
  'ডিসে',
];

/// Index 0 = Monday, matching DateTime.weekday - 1.
const bnWeekdays = [
  'সোমবার',
  'মঙ্গলবার',
  'বুধবার',
  'বৃহস্পতিবার',
  'শুক্রবার',
  'শনিবার',
  'রবিবার',
];

/// Replaces ASCII digits with Bangla digits: "123" -> "১২৩".
String bnDigits(Object? input) {
  final s = input?.toString() ?? '';
  final b = StringBuffer();
  for (final c in s.codeUnits) {
    if (c >= 48 && c <= 57) {
      b.write(_bnDigits[c - 48]);
    } else {
      b.writeCharCode(c);
    }
  }
  return b.toString();
}

/// Replaces Bangla digits with ASCII digits: "১২৩" -> "123".
String toAsciiDigits(String s) {
  final b = StringBuffer();
  for (final r in s.runes) {
    if (r >= 0x09E6 && r <= 0x09EF) {
      b.writeCharCode(48 + r - 0x09E6);
    } else {
      b.writeCharCode(r);
    }
  }
  return b.toString();
}

/// Parses user input that may contain Bangla digits, commas or spaces.
/// Returns null when empty or invalid.
double? parseBnNum(String? input) {
  if (input == null) return null;
  final s = toAsciiDigits(input).replaceAll(',', '').replaceAll(' ', '').trim();
  if (s.isEmpty) return null;
  return double.tryParse(s);
}

int? parseBnInt(String? input) {
  final v = parseBnNum(input);
  return v?.round();
}

/// Groups an integer string the South Asian way: 1234567 -> 12,34,567.
String _groupIndian(String digits) {
  if (digits.length <= 3) return digits;
  final last3 = digits.substring(digits.length - 3);
  var rest = digits.substring(0, digits.length - 3);
  final parts = <String>[];
  while (rest.length > 2) {
    parts.insert(0, rest.substring(rest.length - 2));
    rest = rest.substring(0, rest.length - 2);
  }
  if (rest.isNotEmpty) parts.insert(0, rest);
  return '${parts.join(',')},$last3';
}

/// Formats a number in Bangla digits with Indian grouping.
/// [decimals] fixes decimal places; when null, shows up to 2 decimals only if
/// the value is not whole.
String bnNum(num? value, {int? decimals}) {
  if (value == null) return '—';
  final neg = value < 0;
  final abs = value.abs();
  String fixed;
  if (decimals != null) {
    fixed = abs.toStringAsFixed(decimals);
  } else if (abs == abs.roundToDouble()) {
    fixed = abs.round().toString();
  } else {
    fixed = abs.toStringAsFixed(2);
    fixed = fixed.replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '');
  }
  final dot = fixed.indexOf('.');
  final intPart = dot == -1 ? fixed : fixed.substring(0, dot);
  final frac = dot == -1 ? '' : fixed.substring(dot);
  return bnDigits('${neg ? '−' : ''}${_groupIndian(intPart)}$frac');
}

/// Money: ৳২,৩৩,৬৫০. With [signed], adds + for positive and − for negative.
String bnTaka(num? value, {bool signed = false, int decimals = 0}) {
  if (value == null) return '—';
  final rounded = decimals == 0 ? value.round() : value;
  final body = bnNum(rounded.abs(), decimals: decimals);
  if (signed) {
    if (rounded > 0) return '+৳$body';
    if (rounded < 0) return '−৳$body';
  } else if (rounded < 0) {
    return '−৳$body';
  }
  return '৳$body';
}

/// Percentage with one decimal: ৯৫.০%
String bnPercent(num? value, {int decimals = 1}) {
  if (value == null || value.isNaN || value.isInfinite) return '—';
  return '${bnNum(value, decimals: decimals)}%';
}

DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

bool isSameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

/// "২৯ ডিসেম্বর ২০২৬"
String bnDate(DateTime d, {bool withYear = true}) {
  final s = '${bnDigits(d.day)} ${bnMonths[d.month - 1]}';
  return withYear ? '$s ${bnDigits(d.year)}' : s;
}

/// "২৯ ডিসে"
String bnDateShort(DateTime d) => '${bnDigits(d.day)} ${bnMonthsShort[d.month - 1]}';

/// "আজ", "গতকাল", or "২৯ ডিসেম্বর".
String bnRelativeDay(DateTime d, {DateTime? now}) {
  final today = dateOnly(now ?? DateTime.now());
  final diff = today.difference(dateOnly(d)).inDays;
  if (diff == 0) return 'আজ';
  if (diff == 1) return 'গতকাল';
  return bnDate(d, withYear: d.year != today.year);
}

/// "আজ, মঙ্গলবার ২৯ ডিসেম্বর"
String bnDayHeader(DateTime d, {DateTime? now}) {
  final rel = bnRelativeDay(d, now: now);
  final wd = bnWeekdays[d.weekday - 1];
  final date = bnDate(d, withYear: false);
  if (rel == 'আজ' || rel == 'গতকাল') return '$rel, $wd $date';
  return '$wd $date';
}

/// Age text: "২৯ দিন" under 6 weeks, otherwise "৪১ সপ্তাহ".
String bnAge(int days) {
  if (days < 42) return '${bnDigits(days)} দিন';
  return '${bnDigits(days ~/ 7)} সপ্তাহ';
}

/// "৪ সপ্তাহ ১ দিন"
String bnAgeDetail(int days) {
  final w = days ~/ 7;
  final d = days % 7;
  if (w == 0) return '${bnDigits(d)} দিন';
  if (d == 0) return '${bnDigits(w)} সপ্তাহ';
  return '${bnDigits(w)} সপ্তাহ ${bnDigits(d)} দিন';
}

/// Stores dates as yyyy-MM-dd strings in the database.
String dbDate(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

DateTime parseDbDate(String s) {
  final p = s.split('-');
  return DateTime(int.parse(p[0]), int.parse(p[1]), int.parse(p[2]));
}
