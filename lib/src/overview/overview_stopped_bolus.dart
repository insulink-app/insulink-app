import 'package:flutter/material.dart';
import 'package:insulink/src/injection/bolus_delivery.dart';
import 'package:insulink/src/injection/bolus_delivery_text.dart';
import 'package:insulink/src/injection/bolus_dispatcher.dart';
import 'package:insulink/src/localization/locales.dart';
import 'package:insulink/src/overview/overview_notice.dart';
import 'package:insulink/src/pump/pod_controller.dart';
import 'package:insulink/src/sport/sport_format.dart';
import 'package:insulink/src/theme/status_colors.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

/// What became of a bolus that did not simply run its course: one the user
/// stopped, one the pod refused, or one whose fate the app cannot establish.
///
/// Stays until tapped or swiped away, because in every one of those cases the
/// meal on file carries less insulin than the user asked for, and only they can
/// put that right.
///
/// A bolus the user stopped is told quietly: they did it themselves. One the
/// pod refused, or whose fate is unknown, is drawn in the danger tone with a
/// headline, because the user believes insulin is on its way and acts on that
/// belief; a grey panel was too easy to read past.
class StoppedBolusNotice extends StatelessWidget {
  const StoppedBolusNotice({
    super.key,
    required this.controller,
    required this.dispatcher,
  });

  final PodController controller;
  final BolusDispatcher dispatcher;

  @override
  Widget build(BuildContext context) {
    final message = _message(context);
    if (message == null) {
      return const SizedBox.shrink();
    }
    final failure = controller.cancelledBolus == null
        ? dispatcher.failure
        : null;
    return OverviewNotice(
      dismissKey: 'stopped-bolus',
      icon: failure == null
          ? PhosphorIconsBold.info
          : PhosphorIconsFill.warningOctagon,
      title: failure == null ? null : _failureTitle(context, failure),
      tone: failure == null ? null : context.danger,
      message: message,
      onDismiss: _dismiss,
    );
  }

  String _failureTitle(BuildContext context, BolusDeliveryResult failure) =>
      Locales.string(
        context,
        failure.status == BolusDeliveryStatus.unknown
            ? 'pump.bolus.unconfirmed_title'
            : 'pump.bolus.failed_title',
      );

  /// The stopped-bolus figure wins over a dispatcher failure: it is the more
  /// specific answer, and it carries the number the user needs.
  String? _message(BuildContext context) {
    final stopped = controller.cancelledBolus;
    if (stopped != null) {
      return Locales.string(context, 'pump.bolus.stopped')
          .replaceFirst('#', sportDecimal(stopped.given, 2))
          .replaceFirst('#', sportDecimal(stopped.programmed, 2));
    }
    final failure = dispatcher.failure;
    if (failure == null) {
      return null;
    }
    final reason = failure.detailText(context);
    return '${Locales.string(context, _leadKey(failure))}'
        '${reason == null ? '' : ' $reason'}';
  }

  /// A refusal says no insulin went in; an unknown outcome must not say that.
  /// The dose may be in the body, and a user told otherwise could give it again.
  String _leadKey(BolusDeliveryResult failure) =>
      failure.status == BolusDeliveryStatus.unknown
      ? 'pump.bolus.maybe_delivered'
      : 'pump.bolus.not_delivered';

  void _dismiss() {
    controller.clearCancelledBolus();
    dispatcher.dismissFailure();
  }
}
