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
}
