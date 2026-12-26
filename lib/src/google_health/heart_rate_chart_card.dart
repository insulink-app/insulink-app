import 'package:flutter/material.dart';
import 'package:insulink/src/base/ink_panel.dart';
import 'package:insulink/src/google_health/heart_rate_zones.dart';
import 'package:insulink/src/localization/locales.dart';
import 'package:insulink/src/theme/insulink_theme.dart';

/// The panel a pulse chart sits in, the day's curve and the range bars alike:
/// a key for the violet highlight above the [chart] at a fixed height.
class HeartRateChartCard extends StatelessWidget {
  const HeartRateChartCard({
    super.key,
    required this.zones,
    required this.chart,
  });

  final HeartRateZones zones;
  final Widget chart;

  @override
  Widget build(BuildContext context) {
    return InkPanel(
      padding: const EdgeInsets.fromLTRB(12, 18, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 8),
            child: _key(context),
          ),
          const SizedBox(height: 16),
          SizedBox(height: 240, child: chart),
        ],
      ),
    );
  }

  Widget _key(BuildContext context) {
    final colors = context.ink;
    return Row(
      spacing: 10,
      children: [
        SizedBox(
          width: 16,
          child: Divider(thickness: 1.5, color: colors.pulseHigh),
        ),
        Flexible(
          child: Text(
            Locales.string(
              context,
              'google_health.hr_highlight',
              params: ['${zones.elevated}'],
            ),
            style: InkText.caption.copyWith(color: colors.muted),
          ),
        ),
      ],
    );
  }
}
