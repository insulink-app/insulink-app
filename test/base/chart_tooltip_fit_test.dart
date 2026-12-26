import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Charts sit in panels that clip at their rim (`InkPanel`), so a touch
/// tooltip drawn above the chart box is cut off. Every tooltip therefore has
/// to keep itself inside the chart.
void main() {
  test('every chart tooltip stays inside its chart', () {
    final offenders = <String>[];
    final sources = Directory(
      'lib',
    ).listSync(recursive: true).whereType<File>();
    for (final source in sources.where((file) => file.path.endsWith('.dart'))) {
      final lines = source.readAsLinesSync();
      for (var line = 0; line < lines.length; line++) {
        if (!lines[line].contains('TouchTooltipData(')) {
          continue;
        }
        final block = lines.skip(line).take(8).join('\n');
        if (!block.contains('fitInsideVertically: true')) {
          offenders.add('${source.path}:${line + 1}');
        }
      }
    }
    expect(offenders, isEmpty);
  });
}
