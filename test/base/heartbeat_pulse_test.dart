import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:insulink/src/base/heartbeat_pulse.dart';

void main() {
  Widget heart(int bpm) => HeartbeatPulse(bpm: bpm, child: const SizedBox());

  double scale(WidgetTester tester) =>
      tester.widget<ScaleTransition>(find.byType(ScaleTransition)).scale.value;

  testWidgets('beats once per beat of the given rate', (tester) async {
    await tester.pumpWidget(heart(60));
    await tester.pump(const Duration(milliseconds: 120));
    expect(scale(tester), closeTo(1.18, 0.001));
    await tester.pump(const Duration(milliseconds: 1000));
    expect(scale(tester), closeTo(1.18, 0.001));
  });

  testWidgets('a new rate carries on from the beat under way', (tester) async {
    await tester.pumpWidget(heart(60));
    await tester.pump(const Duration(milliseconds: 120));
    await tester.pumpWidget(heart(120));
    expect(scale(tester), closeTo(1.18, 0.001));
    await tester.pump(const Duration(milliseconds: 500));
    expect(scale(tester), closeTo(1.18, 0.001));
  });

  testWidgets('a rate of zero still beats', (tester) async {
    await tester.pumpWidget(heart(0));
    await tester.pump(const Duration(milliseconds: 240));
    expect(scale(tester), closeTo(1.18, 0.001));
  });
}
