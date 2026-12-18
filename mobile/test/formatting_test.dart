import 'package:flutter_test/flutter_test.dart';

import 'package:nbot_ai/core/formatting.dart';
import 'package:nbot_ai/core/strings.dart';

void main() {
  const en = AppStrings(AppLanguage.english);
  const bn = AppStrings(AppLanguage.bengali);
  final now = DateTime(2026, 12, 18, 15, 30);

  test('isoDate pads month and day', () {
    expect(isoDate(DateTime(2027, 1, 5)), '2027-01-05');
  });

  test('Bengali digits', () {
    expect(toBengaliDigits('Room 2026'), 'Room ২০২৬');
  });

  test('friendly dates in both languages', () {
    expect(friendlyDate(DateTime(2026, 12, 18), en, now: now), 'Today');
    expect(friendlyDate(DateTime(2026, 12, 19), bn, now: now), 'আগামীকাল');
    expect(friendlyDate(DateTime(2026, 12, 17), en, now: now), 'Yesterday');
    expect(friendlyDate(DateTime(2027, 1, 5), en, now: now), '5 Jan');
    expect(friendlyDate(DateTime(2027, 1, 5), bn, now: now), '৫ জানু');
  });

  test('parseAmount cleans input and rejects bad amounts', () {
    expect(parseAmount('১,২৫০.৫'), '1250.5');
    expect(parseAmount(' 450 '), '450');
    expect(parseAmount('0'), isNull);
    expect(parseAmount('1.234'), isNull);
    expect(parseAmount('abc'), isNull);
    expect(parseAmount(''), isNull);
  });

  test('formatMoney groups thousands and hides .00', () {
    expect(formatMoney('1250.50', en), '৳1,250.50');
    expect(formatMoney('1000000.00', en), '৳1,000,000');
    expect(formatMoney('-200.00', en), '-৳200');
    expect(formatMoney('1250.50', bn), '৳১,২৫০.৫০');
  });

  test('month helpers', () {
    expect(monthParam(DateTime(2027, 1)), '2027-01');
    expect(monthTitle(DateTime(2026, 12), en), 'December 2026');
    expect(monthTitle(DateTime(2026, 12), bn), 'ডিসেম্বর ২০২৬');
  });
}
