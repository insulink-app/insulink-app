import 'package:flutter/material.dart';
import 'package:insulink/src/base/ink_panel.dart';
import 'package:insulink/src/base/ink_sheet.dart';
import 'package:insulink/src/base/section_header.dart';
import 'package:insulink/src/injection/pre_bolus/meal_routine.dart';
import 'package:insulink/src/injection/pre_bolus/routine_day_line.dart';
import 'package:insulink/src/injection/pre_bolus/routine_overview.dart';
import 'package:insulink/src/injection/pre_bolus/routine_labels.dart';
import 'package:insulink/src/injection/pre_bolus/routine_row.dart';
import 'package:insulink/src/injection/pre_bolus/routine_sheet.dart';
import 'package:insulink/src/localization/locales.dart';
import 'package:insulink/src/place/geo_place.dart';
import 'package:insulink/src/place/named_place.dart';
import 'package:insulink/src/place/place_editor_page.dart';
import 'package:insulink/src/theme/insulink_theme.dart';
import 'package:intl/intl.dart';

/// What the app has learned about the user's mealtimes, under the settings that
/// shape it: one list, each routine with the weekdays it holds on.
class RoutineOverviewSection extends StatelessWidget {
  const RoutineOverviewSection(this.overview, {super.key, this.onChanged});

  final RoutineOverview overview;

  /// Run after a routine was switched or its place named from one of the rows.
  final VoidCallback? onChanged;

  @override
  Widget build(BuildContext context) {
    final since = overview.since;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 8),
          child: SectionHeader(titleKey: 'profile.pre_bolus.routines.title'),
        ),
        _panel(context),
        if (since != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 10, 8, 0),
            child: Text(
              _text(context, 'since', [_date(context, since)]),
              style: InkText.caption.copyWith(color: context.ink.muted),
            ),
          ),
      ],
    );
  }

  Widget _panel(BuildContext context) {
    if (!overview.enabled) {
      return InkPanel(child: _message(context, 'off', 'off_body'));
    }
    final routines = overview.routines;
    return InkPanel.list(
      rows: [
        Padding(
          padding: const EdgeInsets.all(InkSpace.panelPadding),
          child: RoutineDayLine(routines),
        ),
        for (final routine in routines)
          RoutineRow(
            routine,
            lead: overview.lead,
            name: overview.named.byId(routine.place.namedId)?.name,
            home: overview.home,
            off: overview.switchedOff.isOff(routine),
            onTap: () => _openRoutine(context, routine),
          ),
        if (routines.isEmpty)
          Padding(
            padding: const EdgeInsets.all(InkSpace.panelPadding),
            child: _nothingFound(context),
          ),
      ],
    );
  }

  /// The routine's sheet, then its place when the user asked for it there.
  Future<void> _openRoutine(BuildContext context, MealRoutine routine) async {
    final named = overview.named.byId(routine.place.namedId);
    final wantsPlace = await showInkSheet<bool>(
      context: context,
      builder: (_) => RoutineSheet(
        labels: RoutineLabels(routine, name: named?.name, home: overview.home),
        switchedOff: overview.switchedOff,
        placeNamed: named != null,
      ),
    );
    onChanged?.call();
    if (wantsPlace == true && context.mounted) {
      await _openPlace(context, routine.place);
    }
  }

  Future<void> _openPlace(BuildContext context, GeoPlace place) async {
    final known = overview.named.byId(place.namedId);
    final draft =
        known ??
        NamedPlace.create(
          name: overview.home?.isNear(place) ?? false
              ? _text(context, 'home')
              : '',
          center: place,
          radiusMeters: NamedPlace.defaultRadiusMeters,
        );
    final editor = PlaceEditorPage(draft: draft, isSaved: known != null);
    if (await editor.open(context)) {
      onChanged?.call();
    }
  }

  Widget _nothingFound(BuildContext context) {
    if (!overview.hasLocation) {
      return _message(context, 'no_location', 'no_location_body');
    }
    return _message(context, 'none', 'none_body');
  }

  Widget _message(BuildContext context, String titleKey, String bodyKey) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 4,
      children: [
        Text(_text(context, titleKey), style: InkText.rowTitle),
        Text(
          _text(context, bodyKey),
          style: InkText.label.copyWith(color: context.ink.muted),
        ),
      ],
    );
  }

  String _date(BuildContext context, DateTime day) =>
      DateFormat.MMMd(Localizations.localeOf(context).languageCode).format(day);

  String _text(
    BuildContext context,
    String key, [
    List<String> params = const [],
  ]) => Locales.string(
    context,
    'profile.pre_bolus.routines.$key',
    params: params,
  );
}
