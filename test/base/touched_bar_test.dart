import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:insulink/src/base/touched_bar.dart';

void main() {
  const color = Color(0xFF3346C8);

  test('untouched, every bar keeps its colour', () {
    const none = TouchedBar(position: null, count: 10);
    expect(none.tint(color, 3), color);
  });

  test('the touched bar keeps its colour, the others fade', () {
    const third = TouchedBar(position: 2, count: 10);
    expect(third.tint(color, 2), color);
    expect(third.tint(color, 3).a, closeTo(0.3, 0.001));
  });

  test('the tooltip opens beside the bar, towards the middle', () {
    const left = TouchedBar(position: 1, count: 10);
    const right = TouchedBar(position: 8, count: 10);
    expect(left.tooltipSide, FLHorizontalAlignment.right);
    expect(left.tooltipOffset(10), 13);
    expect(right.tooltipSide, FLHorizontalAlignment.left);
    expect(right.tooltipOffset(10), -13);
  });
}
