import 'strings.dart';

/// 2026-12-18 -> "2026-12-18", the format the server expects.
String isoDate(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// "123" -> "১২৩"
String toBengaliDigits(String input) {
  const bn = ['০', '১', '২', '৩', '৪', '৫', '৬', '৭', '৮', '৯'];
  return input.replaceAllMapped(RegExp(r'[0-9]'), (m) => bn[int.parse(m[0]!)]);
}

DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

/// A short, friendly date: "Today", "Tomorrow", "Yesterday" or "18 Dec" (in Bengali too).
String friendlyDate(DateTime date, AppStrings s, {DateTime? now}) {
  final today = dateOnly(now ?? DateTime.now());
  final diff = dateOnly(date).difference(today).inDays;
  if (diff == 0) return s.today;
  if (diff == 1) return s.tomorrow;
  if (diff == -1) return s.yesterday;
  final text = '${date.day} ${s.monthShort(date.month)}';
  return s.isBengali ? toBengaliDigits(text) : text;
}
