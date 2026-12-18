import 'dart:collection';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:insulink/src/analysis/account_glucose_range.dart';

void main() {
  const minute = Duration.millisecondsPerMinute;
  const fromMs = 1000 * minute;
  const toMs = 1010 * minute;

  String reply(List<({int time, num value})> entries) => jsonEncode({
    'success': true,
    'entries': [
      for (final entry in entries) {'time': entry.time, 'value': entry.value},
    ],
  });

  test('a reply becomes readings by epoch minute in mg/dL', () {
    final body = reply([(time: fromMs + 5 * minute, value: 131.6)]);
    final readings = AccountGlucoseReply(body).readings(fromMs, toMs)!;
    expect(readings, {1005: 132});
  });

  test('an api without range bounds is trimmed to the window', () {
    final body = reply([
      (time: fromMs - minute, value: 90),
      (time: fromMs, value: 100),
      (time: toMs, value: 110),
      (time: toMs + minute, value: 120),
    ]);
    final readings = AccountGlucoseReply(body).readings(fromMs, toMs)!;
    expect(readings.keys, [1000, 1010]);
  });

  test('a failed reply reads as nothing', () {
    final body = jsonEncode({'success': false});
    expect(AccountGlucoseReply(body).readings(fromMs, toMs), isNull);
  });

  test('only a window older than the phone keeps goes to the account', () {
    final range = AccountGlucoseRange();
    final now = DateTime(2024, 6, 1);
    final recent = now.subtract(const Duration(days: 30));
    final old = now.subtract(const Duration(days: 120));
    expect(range.reachesPastPhone(recent, now: now), isFalse);
    expect(range.reachesPastPhone(old, now: now), isTrue);
  });

  test('before anything is read the phone archive is the window', () {
    final phone = SplayTreeMap<int, int>.of({1000: 100});
    expect(AccountGlucoseRange().mergedWith(phone), same(phone));
  });
}
