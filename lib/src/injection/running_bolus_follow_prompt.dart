import 'package:flutter/material.dart';
import 'package:insulink/src/base/ink_dialog.dart';
import 'package:insulink/src/localization/locales.dart';
import 'package:insulink/src/pump/pod_controller.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

/// Asks whether a bolus should follow the manual one the pod is still giving.
///
/// The pod takes no second bolus while one runs. Refusing the second outright
/// guarded against a double tap, but a second helping a minute into a three
/// minute bolus is no double tap, and time cannot tell the two apart. So the
/// user says which it is: the dialog names how long the running bolus still
/// takes, and only "Deliver" lets the new one wait for it.
class RunningBolusFollowPrompt {
  const RunningBolusFollowPrompt(this.controller);

  final PodController controller;

  /// Null when no manual bolus runs and there is nothing to ask; otherwise
  /// whether the user wants the new dose to follow it.
  ///
  /// The store is re-read first: a dose from a notification is started by the
  /// service isolate, and this one's copy cannot have seen it.
  Future<bool?> ask(BuildContext context) async {
    await controller.store.reload();
    final running = controller.runningBolus;
    if (running == null || running.automated || !context.mounted) {
      return null;
    }
    var follows = false;
    await InkDialog(
      icon: PhosphorIconsBold.hourglassMedium,
      title: Locales.string(
        context,
        'injection.follow.title',
      ).replaceFirst('#', _clock(running.remaining(DateTime.now()))),
      messageKey: 'injection.follow.body',
      actionKey: 'injection.follow.confirm',
      cancelKey: 'alert.cancel',
      onAction: () => follows = true,
    ).show(context);
    return follows;
  }

  String _clock(Duration left) =>
      '${left.inMinutes}:${(left.inSeconds % 60).toString().padLeft(2, '0')}';
}
