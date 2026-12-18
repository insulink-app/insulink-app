import 'package:flutter/material.dart';
import 'package:insulink/src/base/ink_panel.dart';
import 'package:insulink/src/base/section_header.dart';
import 'package:insulink/src/localization/locales.dart';
import 'package:insulink/src/theme/insulink_theme.dart';

/// Stands in for [RoutineOverviewSection] while the routines are looked for:
/// the same header and panel, the day line and three rows drawn as blocks in
/// the empty-segment colour. It pulses gently, and holds still when the system
/// asks for no motion.
class RoutineOverviewSkeleton extends StatefulWidget {
  const RoutineOverviewSkeleton({super.key});

  static const int _rows = 3;

  @override
  State<RoutineOverviewSkeleton> createState() =>
      _RoutineOverviewSkeletonState();
}

class _RoutineOverviewSkeletonState extends State<RoutineOverviewSkeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
    lowerBound: 0.45,
  );

  /// Pulses only while the system allows motion, so a page asked to hold still
  /// has no ticker running behind it.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _pulse.stop();
    } else {
      _pulse.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: Locales.string(context, 'profile.pre_bolus.routines.loading'),
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 8),
            child: SectionHeader(titleKey: 'profile.pre_bolus.routines.title'),
          ),
          MediaQuery.disableAnimationsOf(context)
              ? _panel()
              : FadeTransition(opacity: _pulse, child: _panel()),
        ],
      ),
    );
  }

  Widget _panel() => InkPanel.list(
    rows: [
      const Padding(
        padding: EdgeInsets.all(InkSpace.panelPadding),
        child: _SkeletonBlock(height: 44),
      ),
      for (var row = 0; row < RoutineOverviewSkeleton._rows; row++)
        const _RoutineRowSkeleton(),
    ],
  );
}

/// One routine row in outline: time, place with size and weekdays, and the
/// days it rests on, where [RoutineRow] puts them.
class _RoutineRowSkeleton extends StatelessWidget {
  const _RoutineRowSkeleton();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(
        horizontal: InkSpace.panelPadding,
        vertical: 14,
      ),
      child: Row(
        spacing: 12,
        children: [
          _SkeletonBlock(width: 60, height: 22),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 7,
              children: [
                _SkeletonBlock(width: 110, height: 15),
                _SkeletonBlock(width: 150, height: 12),
                _SkeletonBlock(width: 90, height: 10),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            spacing: 7,
            children: [
              _SkeletonBlock(width: 44, height: 15),
              _SkeletonBlock(width: 32, height: 10),
            ],
          ),
        ],
      ),
    );
  }
}

class _SkeletonBlock extends StatelessWidget {
  const _SkeletonBlock({this.width, required this.height});

  final double? width;
  final double height;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: context.ink.line,
        borderRadius: BorderRadius.circular(height / 2),
      ),
    );
  }
}
