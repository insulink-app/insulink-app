import 'package:insulink/src/cgm/account_event_log.dart';
import 'package:insulink/src/injection/bolus_delivery.dart';

/// Writes a bolus that did not go in to the [AccountEventLog], so the record
/// outlives the notice the user swipes away.
///
/// Two types, because they mean different things to whoever reads them later:
/// [failedType] is a refusal (no insulin went in), [unconfirmedType] an answer
/// that never came (it may have). The value is the dose that was asked for in
/// hundredths of a unit, because the event log carries whole numbers; a pod
/// pulse is 0.05 U, so nothing is rounded away.
class BolusFailureLog {
  const BolusFailureLog();

  static const failedType = 'bolus_failed';
  static const unconfirmedType = 'bolus_unconfirmed';

  Future<void> record(BolusDeliveryResult outcome, double units) async {
    if (!outcome.needsAttention) {
      return;
    }
    const log = AccountEventLog();
    await log.record(_type(outcome), value: log.hundredths(units));
  }

  String _type(BolusDeliveryResult outcome) =>
      outcome.status == BolusDeliveryStatus.unknown
      ? unconfirmedType
      : failedType;
}
