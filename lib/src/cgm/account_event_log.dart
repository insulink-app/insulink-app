import 'package:flutter/foundation.dart';
import 'package:insulink/src/cgm/cgm_store.dart';
import 'package:insulink/src/cgm/event_sync.dart';

/// Writes one event to the event log and sends it to the account's `events`
/// table, from either isolate. Every type it is given is listed in
/// `docs/EVENTS.md`.
///
/// Opens its own store: the caller may live in the UI isolate, the service
/// isolate, or a notification callback, and none of them can be trusted to
/// hold a fresh one.
///
/// Never throws: it runs next to a pump command or an alarm, and a log that
/// cannot be written must not take either down with it. A failed send is
/// retried by the service's next [EventSync] run.
class AccountEventLog {
  const AccountEventLog();

  Future<void> record(String type, {int? value, String? detail}) async {
    try {
      final store = await CgmStore.open();
      await store.addEvent(type, value: value, detail: detail);
      await EventSync().sync(store, debugPrint);
    } catch (error) {
      debugPrint('event $type not logged: $error');
    }
  }

  /// [units] in the hundredths every insulin event carries, so a 0.05 U pulse
  /// survives the whole-number log.
  int hundredths(double units) => (units * 100).round();
}
