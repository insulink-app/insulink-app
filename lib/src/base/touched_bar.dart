import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/painting.dart';

/// The bar of a bar chart a finger rests on, among [count] bars: it keeps its
/// colour while the others fade, and its tooltip goes beside it, towards the
/// middle of the chart, so the bar being read stays in full view.
class TouchedBar {
  const TouchedBar({required this.position, required this.count});

  /// The bar's place from the left, null while nothing is touched.
  final int? position;
  final int count;

  static const double _fade = 0.3;
  static const double _gap = 8;

  /// [color] for the bar at [bar]: faded while another bar is touched.
  Color tint(Color color, int bar) {
    if (position == null || position == bar) {
      return color;
    }
    return color.withValues(alpha: color.a * _fade);
  }

  bool get _inLeftHalf => (position ?? 0) < count / 2;

  /// The side of the bar the tooltip opens to.
  FLHorizontalAlignment get tooltipSide =>
      _inLeftHalf ? FLHorizontalAlignment.right : FLHorizontalAlignment.left;

  /// How far the tooltip is moved off the middle of a bar [rodWidth] wide.
  double tooltipOffset(double rodWidth) =>
      (_inLeftHalf ? 1 : -1) * (rodWidth / 2 + _gap);
}
