import 'package:flutter_test/flutter_test.dart';
import 'package:insulink/src/cgm/event_facts.dart';

/// A detail with facts has to read back as it was written, and a bare slug
/// has to stay what it always was.
void main() {
  test('writes the slug first, then its facts', () {
    const facts = EventFacts('below_floor', {'glucose': '96', 'trend': '-0.4'});

    expect(facts.encode(), 'below_floor,glucose=96,trend=-0.4');
    expect(const EventFacts(null, {'meal': '7'}).encode(), 'meal=7');
    expect(const EventFacts(null).encode(), isNull);
  });

  test('reads a detail back', () {
    final read = EventFacts.parse('early,glucose=96,trend=-1.4');

    expect(read.slug, 'early');
    expect(read.facts, {'glucose': '96', 'trend': '-1.4'});
  });

  test('a bare slug, a bare number and no detail read as before', () {
    expect(EventFacts.parse('occlusion').slug, 'occlusion');
    expect(EventFacts.parse('60').slug, '60');
    expect(EventFacts.parse('meal=7').slug, isNull);
    expect(EventFacts.parse(null).slug, isNull);
  });
}
