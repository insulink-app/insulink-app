import 'dart:async';

/// Keeps the service isolate's pod work to one session at a time.
///
/// The poll, the split bolus, the automation and a dose asked for from a
/// notification all reach the pod under the SAME lease owner, on purpose: they
/// must not lock each other out across isolates. That also means the lease
/// cannot keep them apart inside this isolate, and two of them running at once
/// put two sessions on the one pod. Everything that talks to the pod from the
/// service therefore goes through this gate.
///
/// Periodic work can skip a turn ([isHeld]); a dose somebody asked for waits
/// ([hold]).
class PodWorkGate {
  Future<void>? _held;

  /// Whether some pod work is running right now.
  bool get isHeld => _held != null;

  /// Runs [work] once nothing else holds the gate, and holds it meanwhile.
  ///
  /// Waiters re-check after every release, so two of them woken by the same
  /// release still run one after the other.
  Future<T> hold<T>(Future<T> Function() work) async {
    while (_held != null) {
      await _held;
    }
    final release = Completer<void>();
    _held = release.future;
    try {
      return await work();
    } finally {
      _held = null;
      release.complete();
    }
  }
}
