import 'package:flutter_test/flutter_test.dart';
import 'package:insulink/src/cgm/event_sync.dart';

void main() {
  final sync = EventSync();
  final at = DateTime(2026, 12, 22, 8);

  test('the data string round-trips every shape an event can have', () {
    final shapes = <(int?, String?)>[
      (62, null),
      (null, 'occlusion'),
      (150, '60'),
      (null, null),
    ];
    for (final (value, detail) in shapes) {
      final data = sync.encodeData((
        time: at,
        type: 'any',
        value: value,
        detail: detail,
      ));
      expect(sync.decodeData(data), (value, detail));
    }
  });

  test('a glucose value from before the detail field still reads', () {
    expect(sync.decodeData('62'), (62, null));
    expect(sync.decodeData(''), (null, null));
  });
}
