/// An event's detail when it carries more than its slug: the slug first, then
/// the numbers that belong to it, `below_floor,glucose=96,trend=-0.4`
/// (`docs/EVENTS.md`). A detail without facts is the bare slug, as it always
/// was, and one without a slug starts with its first fact.
class EventFacts {
  const EventFacts(this.slug, [this.facts = const {}]);

  /// Reads a detail back. A part with `=` is a fact, the first part without
  /// one the slug.
  factory EventFacts.parse(String? detail) {
    final parts = (detail ?? '').split(',').where((part) => part.isNotEmpty);
    return EventFacts(parts.where((part) => !part.contains('=')).firstOrNull, {
      for (final part in parts.where((part) => part.contains('=')))
        part.substring(0, part.indexOf('=')): part.substring(
          part.indexOf('=') + 1,
        ),
    });
  }

  final String? slug;
  final Map<String, String> facts;

  /// The detail for the event log, null when there is nothing to say.
  String? encode() {
    final parts = [
      ?slug,
      for (final fact in facts.entries) '${fact.key}=${fact.value}',
    ];
    return parts.isEmpty ? null : parts.join(',');
  }
}
