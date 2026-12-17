import 'package:flutter/material.dart';
import 'package:insulink/src/base/ink_panel.dart';
import 'package:insulink/src/base/list_row.dart';
import 'package:insulink/src/base/section_header.dart';
import 'package:insulink/src/localization/locales.dart';
import 'package:insulink/src/place/geo_place.dart';
import 'package:insulink/src/place/named_place.dart';
import 'package:insulink/src/place/place_distance_text.dart';
import 'package:insulink/src/place/place_editor_page.dart';
import 'package:insulink/src/place/place_overview.dart';
import 'package:insulink/src/place/place_suggestions.dart';
import 'package:insulink/src/theme/insulink_theme.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

/// The settings page of the user's places (`docs/PLACES.md`): what they named,
/// and below it where they are often, which only needs a name.
class PlacesSection extends StatefulWidget {
  const PlacesSection({super.key});

  @override
  State<PlacesSection> createState() => _PlacesSectionState();
}

class _PlacesSectionState extends State<PlacesSection> {
  PlaceOverview? _overview;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    final overview = await PlaceOverview.load(DateTime.now());
    if (mounted) {
      setState(() => _overview = overview);
    }
  }

  Future<void> _edit(NamedPlace place, {bool isSaved = false}) async {
    if (await PlaceEditorPage(draft: place, isSaved: isSaved).open(context)) {
      await _reload();
    }
  }

  Future<void> _name(GeoPlace place, {String name = ''}) => _edit(
    NamedPlace.create(
      name: name,
      center: place,
      radiusMeters: NamedPlace.defaultRadiusMeters,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final overview = _overview;
    if (overview == null) {
      return _loading(context);
    }
    final named = overview.named.all;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (named.isNotEmpty) ...[
          _header('mine', topGap: 0),
          InkPanel.list(rows: [for (final place in named) _namedRow(place)]),
        ],
        _header('suggested', topGap: named.isEmpty ? 0 : InkSpace.sectionGap),
        _suggestions(overview),
        const SizedBox(height: InkSpace.sectionGap),
        InkPanel.list(rows: [_addRow(overview)]),
      ],
    );
  }

  Widget _header(String key, {required double topGap}) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 8),
    child: SectionHeader(titleKey: 'profile.places.$key', topGap: topGap),
  );

  Widget _namedRow(NamedPlace place) => ListRow(
    icon: PhosphorIconsBold.mapPin,
    title: place.name,
    subtitle: _text('around', ['${place.radiusMeters}']),
    trailing: _chevron(),
    onTap: () => _edit(place, isSaved: true),
  );

  Widget _suggestions(PlaceOverview overview) {
    if (overview.suggestions.isEmpty) {
      return InkPanel(child: _message('none', 'none_body'));
    }
    return InkPanel.list(
      rows: [
        for (final suggestion in overview.suggestions)
          _suggestionRow(suggestion, overview.home),
      ],
    );
  }

  Widget _suggestionRow(PlaceSuggestion suggestion, GeoPlace? home) => ListRow(
    icon: suggestion.isHome
        ? PhosphorIconsBold.house
        : PhosphorIconsBold.mapPinPlus,
    title: _suggestionTitle(suggestion, home),
    subtitle: _text('days', [
      '${suggestion.days}',
      '${suggestion.time.inHours}',
    ]),
    trailing: _chevron(),
    onTap: () => _name(
      suggestion.place,
      name: suggestion.isHome ? _text('home_name') : '',
    ),
  );

  String _suggestionTitle(PlaceSuggestion suggestion, GeoPlace? home) {
    if (suggestion.isHome) {
      return _text('suggested_home');
    }
    return home == null
        ? _text('frequent')
        : suggestion.place.distanceText(context, home);
  }

  Widget _addRow(PlaceOverview overview) {
    final start = overview.lastKnown ?? overview.home;
    return ListRow(
      icon: PhosphorIconsBold.plus,
      tone: ListRowTone.neutral,
      title: _text('add'),
      subtitle: start == null ? _text('unavailable') : null,
      onTap: start == null ? null : () => _name(start),
    );
  }

  Widget _chevron() =>
      Icon(PhosphorIconsBold.caretRight, size: 18, color: context.ink.muted);

  Widget _loading(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 48),
    child: Column(
      spacing: 16,
      children: [
        const CircularProgressIndicator(),
        Text(
          _text('loading'),
          style: InkText.label.copyWith(color: context.ink.muted),
        ),
      ],
    ),
  );

  Widget _message(String titleKey, String bodyKey) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 4,
    children: [
      Text(_text(titleKey), style: InkText.rowTitle),
      Text(
        _text(bodyKey),
        style: InkText.label.copyWith(color: context.ink.muted),
      ),
    ],
  );

  String _text(String key, [List<String> params = const []]) =>
      Locales.string(context, 'profile.places.$key', params: params);
}
