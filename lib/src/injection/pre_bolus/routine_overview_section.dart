import 'package:flutter/material.dart';
import 'package:insulink/src/base/ink_panel.dart';
import 'package:insulink/src/base/section_header.dart';
import 'package:insulink/src/base/segmented_toggle.dart';
import 'package:insulink/src/injection/pre_bolus/routine_day_line.dart';
import 'package:insulink/src/injection/pre_bolus/routine_overview.dart';
import 'package:insulink/src/injection/pre_bolus/routine_row.dart';
import 'package:insulink/src/localization/locales.dart';
import 'package:insulink/src/place/geo_place.dart';
import 'package:insulink/src/place/named_place.dart';
import 'package:insulink/src/place/place_editor_page.dart';
import 'package:insulink/src/theme/insulink_theme.dart';
import 'package:intl/intl.dart';

/// What the app has learned about the user's mealtimes, under the settings that
/// shape it. Opens on the kind of day today is.
class RoutineOverviewSection extends StatefulWidget {
  const RoutineOverviewSection(
    this.overview, {
    super.key,
    this.onPlacesChanged,
  });

  final RoutineOverview overview;

  /// Run after a place was named or changed from one of the rows.
  final VoidCallback? onPlacesChanged;

  @override
  State<RoutineOverviewSection> createState() => _RoutineOverviewSectionState();
}

class _RoutineOverviewSectionState extends State<RoutineOverviewSection> {
  bool _weekend = DateTime.now().weekday >= DateTime.saturday;

  @override
  Widget build(BuildContext context) {
    final overview = widget.overview;
    final since = overview.since;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 8),
          child: SectionHeader(titleKey: 'profile.pre_bolus.routines.title'),
        ),
        _panel(overview),
        if (since != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 10, 8, 0),
            child: Text(
              _text('since', [_date(since)]),
              style: InkText.caption.copyWith(color: context.ink.muted),
            ),
          ),
      ],
    );
  }

  Widget _panel(RoutineOverview overview) {
    if (!overview.enabled) {
      return InkPanel(child: _message('off', 'off_body'));
    }
    final routines = _weekend ? overview.weekend : overview.weekday;
    return InkPanel.list(
      rows: [
        _day(overview),
        for (final routine in routines)
          RoutineRow(
            routine,
            lead: overview.lead,
            name: overview.named.byId(routine.place.namedId)?.name,
            home: overview.home,
            onTap: () => _openPlace(overview, routine.place),
          ),
        if (routines.isEmpty)
          Padding(
            padding: const EdgeInsets.all(InkSpace.panelPadding),
            child: _nothingFound(overview),
          ),
      ],
    );
  }

  Future<void> _openPlace(RoutineOverview overview, GeoPlace place) async {
    final known = overview.named.byId(place.namedId);
    final draft =
        known ??
        NamedPlace.create(
          name: overview.home?.isNear(place) ?? false ? _text('home') : '',
          center: place,
          radiusMeters: NamedPlace.defaultRadiusMeters,
        );
    final editor = PlaceEditorPage(draft: draft, isSaved: known != null);
    if (await editor.open(context)) {
      widget.onPlacesChanged?.call();
    }
  }

  Widget _day(RoutineOverview overview) {
    return Padding(
      padding: const EdgeInsets.all(InkSpace.panelPadding),
      child: Column(
        spacing: 12,
        children: [
          SegmentedToggle<bool>(
            options: [
              (value: false, label: _text('weekdays')),
              (value: true, label: _text('weekend')),
            ],
            selected: _weekend,
            onChanged: (weekend) => setState(() => _weekend = weekend),
          ),
          RoutineDayLine(_weekend ? overview.weekend : overview.weekday),
        ],
      ),
    );
  }

  Widget _nothingFound(RoutineOverview overview) {
    if (!overview.hasLocation) {
      return _message('no_location', 'no_location_body');
    }
    return _message(_weekend ? 'none_weekend' : 'none_weekdays', 'none_body');
  }

  Widget _message(String titleKey, String bodyKey) {
    return Column(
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
  }

  String _date(DateTime day) =>
      DateFormat.MMMd(Localizations.localeOf(context).languageCode).format(day);

  String _text(String key, [List<String> params = const []]) => Locales.string(
    context,
    'profile.pre_bolus.routines.$key',
    params: params,
  );
}
