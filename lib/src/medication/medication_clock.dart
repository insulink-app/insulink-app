import 'dart:async';

import 'package:flutter/widgets.dart';

/// Rebuilds [builder] with the current time twice a minute, so a dose turns
/// due while the screen is open.
class MedicationClock extends StatefulWidget {
  const MedicationClock({super.key, required this.builder});

  final Widget Function(BuildContext context, DateTime now) builder;

  @override
  State<MedicationClock> createState() => _MedicationClockState();
}

class _MedicationClockState extends State<MedicationClock> {
  late final Timer _beat = Timer.periodic(
    const Duration(seconds: 30),
    (_) => setState(() {}),
  );

  @override
  void initState() {
    super.initState();
    _beat;
  }

  @override
  void dispose() {
    _beat.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, DateTime.now());
}
