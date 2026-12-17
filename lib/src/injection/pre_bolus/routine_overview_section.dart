import 'package:flutter/material.dart';
import 'package:insulink/src/base/ink_panel.dart';
import 'package:insulink/src/base/section_header.dart';
import 'package:insulink/src/base/segmented_toggle.dart';
import 'package:insulink/src/injection/pre_bolus/routine_day_line.dart';
import 'package:insulink/src/injection/pre_bolus/routine_overview.dart';
import 'package:insulink/src/injection/pre_bolus/routine_row.dart';
import 'package:insulink/src/localization/locales.dart';
import 'package:insulink/src/theme/insulink_theme.dart';
import 'package:intl/intl.dart';

/// What the app has learned about the user's mealtimes, under the settings that
/// shape it. Opens on the kind of day today is.
class RoutineOverviewSection extends StatefulWidget {
  const RoutineOverviewSection(this.overview, {super.key});

  final RoutineOverview overview;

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
          RoutineRow(routine, lead: overview.lead, home: overview.home),
        if (routines.isEmpty)
          Padding(
            padding: const EdgeInsets.all(InkSpace.panelPadding),
            child: _nothingFound(overview),
          ),
      ],
    );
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
