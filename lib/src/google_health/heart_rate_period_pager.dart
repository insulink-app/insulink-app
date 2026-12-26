import 'package:flutter/material.dart';
import 'package:insulink/src/base/day_pager.dart';
import 'package:insulink/src/google_health/heart_rate_period.dart';
import 'package:insulink/src/localization/locales.dart';
import 'package:intl/intl.dart';

/// Steps through the weeks or months of the heart-rate page, never past the
/// running one: "1 Dec to 7 Dec" for a week, "December 2026" for a month.
class HeartRatePeriodPager extends StatelessWidget {
  const HeartRatePeriodPager({
    super.key,
    required this.period,
    required this.onShow,
  });

  final HeartRatePeriod period;
  final ValueChanged<HeartRatePeriod> onShow;

  @override
  Widget build(BuildContext context) {
    final next = period.next;
    final monthly = period.monthly;
    return DayPager(
      date: period.start,
      label: _label(context),
      previousLabelKey: monthly
          ? 'date.previous_month'
          : 'analysis.weekly.previous',
      nextLabelKey: monthly ? 'date.next_month' : 'analysis.weekly.next',
      onPrevious: () => onShow(period.previous),
      onNext: next.start.isAfter(DateTime.now()) ? null : () => onShow(next),
    );
  }

  String _label(BuildContext context) {
    final locale = Localizations.localeOf(context).toLanguageTag();
    if (period.monthly) {
      return DateFormat.yMMMM(locale).format(period.start);
    }
    final format = DateFormat.MMMd(locale);
    return Locales.string(
      context,
      'date.range',
      params: [format.format(period.start), format.format(period.lastDay)],
    );
  }
}
