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

/// "১২৩.৫০" -> "123.50", so people can type amounts with Bengali digits.
String toLatinDigits(String input) {
  const bn = '০১২৩৪৫৬৭৮৯';
  return input.replaceAllMapped(RegExp('[০-৯]'), (m) => bn.indexOf(m[0]!).toString());
}

/// Cleans what the user typed into an amount the server accepts, or returns null if it isn't one.
/// "১,২৫০.৫" -> "1250.5"; "0", "abc", "1.234" -> null
String? parseAmount(String typed) {
  final text = toLatinDigits(typed).replaceAll(',', '').trim();
  if (!RegExp(r'^\d{1,10}(\.\d{1,2})?$').hasMatch(text)) return null;
  if (double.parse(text) <= 0) return null;
  return text;
}

/// "1250.50" -> "৳1,250.50"; "1250.00" -> "৳1,250"; in Bengali with Bengali digits.
String formatMoney(String amount, AppStrings s) {
  var text = amount;
  final negative = text.startsWith('-');
  if (negative) text = text.substring(1);
  final parts = text.split('.');
  final whole = parts[0].replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ',');
  final cents = parts.length > 1 && parts[1] != '00' && parts[1] != '0' ? '.${parts[1]}' : '';
  final result = '${negative ? '-' : ''}৳$whole$cents';
  return s.isBengali ? toBengaliDigits(result) : result;
}

/// 2026-12 as the server expects it.
String monthParam(DateTime month) =>
    '${month.year.toString().padLeft(4, '0')}-${month.month.toString().padLeft(2, '0')}';

/// "December 2026" / "ডিসেম্বর ২০২৬"
String monthTitle(DateTime month, AppStrings s) {
  final text = '${s.monthLong(month.month)} ${month.year}';
  return s.isBengali ? toBengaliDigits(text) : text;
}

/// "12:20" -> "12:20 PM" (Bengali digits in Bengali).
String friendlyTime(String hhmm, AppStrings s) {
  final parts = hhmm.split(':');
  final h = int.parse(parts[0]);
  final m = parts[1].padLeft(2, '0');
  final h12 = h % 12 == 0 ? 12 : h % 12;
  final text = '$h12:$m ${h < 12 ? 'AM' : 'PM'}';
  return s.isBengali ? toBengaliDigits(text) : text;
}

/// TimeOfDay-like hour and minute -> "09:05", the format the server stores.
String hhmm(int hour, int minute) => '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';

/// "Friday, 18 December" / "শুক্রবার, ১৮ ডিসেম্বর"
String longDate(DateTime d, AppStrings s) {
  final text = '${s.weekday(d.weekday)}, ${d.day} ${s.monthLong(d.month)}';
  return s.isBengali ? toBengaliDigits(text) : text;
}
