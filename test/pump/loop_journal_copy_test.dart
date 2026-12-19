import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:insulink/src/pump/loop/loop_decision.dart';
import 'package:insulink/src/pump/pod_store.dart';
import 'package:insulink/src/pump/loop/loop_journal_copy_button.dart';

/// The copied text is what gets analysed after an incident, so it has to carry
/// every cycle with the inputs it was decided on, in the order the page shows.
void main() {
  final newest = PodLoopCycle(
    at: DateTime(2026, 12, 18, 21, 5),
    unitsPerHour: 0.25,
    scheduledUnitsPerHour: 0.25,
    reason: LoopReason.correcting,
    delivered: true,
    boundBy: LoopBound.maxIob,
    mgdl: 224,
    trendPerMinute: 3.5,
    iobUnits: 3.4,
  );
  final older = PodLoopCycle(
    at: DateTime(2026, 12, 18, 21),
    unitsPerHour: 0,
    scheduledUnitsPerHour: 0.25,
    reason: LoopReason.correcting,
    delivered: false,
  );

  test('every cycle is copied with its inputs, newest first', () {
    final copied =
        jsonDecode(LoopJournalCopyButton.textOf([newest, older])) as List;

    expect(copied, hasLength(2));
    expect(copied.first, newest.toJson());
    expect(copied.first['mgdl'], 224);
    expect(copied.first['bound'], 'maxIob');
    expect(copied.last['sent'], isFalse);
  });

  test('the copied text reads back as the same cycles', () {
    final copied =
        jsonDecode(LoopJournalCopyButton.textOf([newest, older])) as List;
    final read = PodLoopCycle.fromJson(copied.first as Map<String, dynamic>);

    expect(read.at, newest.at);
    expect(read.iobUnits, 3.4);
    expect(read.boundBy, LoopBound.maxIob);
  });

  test('an empty journal copies as an empty list', () {
    expect(LoopJournalCopyButton.textOf(const []), '[]');
  });
}
