import 'package:insulink/src/pump/pod_store.dart';
import 'package:insulink/src/request/request.dart';
import 'package:insulink/src/request/response_json.dart';

/// Hands the automation journal to the account, which keeps every cycle and
/// every stop for good. The phone keeps only the newest
/// [PodLoopJournal.maxCycles] cycles and drops them with the pod.
///
/// Append only, like [InsulinSync]: a cycle is a decision already made, so the
/// account inserts the times it has not seen and a repeated push is harmless.
/// Only what the account accepted is marked: the newest accepted cycle time,
/// and the accepted stops leave the queue. Best-effort, retried on the next pod
/// poll, and it drains a backlog in batches within one push.
class LoopJournalSync {
  const LoopJournalSync();

  /// The most cycles in one request. Below the account's own limit of 300, so
  /// a success always means the whole batch was taken.
  static const int batchSize = 100;

  /// Pushes batches until nothing is left or one is not accepted.
  Future<void> push(PodStore store) async {
    var accepted = true;
    while (accepted && _hasPending(store)) {
      accepted = await _pushBatch(store);
    }
  }

  bool _hasPending(PodStore store) =>
      store.unpushedLoopCycles.isNotEmpty || store.pendingLoopStops.isNotEmpty;

  Future<bool> _pushBatch(PodStore store) async {
    final cycles = store.unpushedLoopCycles.take(batchSize).toList();
    final stops = store.pendingLoopStops;
    final response = await Request.post(
      url: '/insulin/loop/sync/',
      body: journalBody(cycles, stops),
    ).send(null);
    if (!response.isApiSuccess) {
      return false;
    }
    await _markAccepted(store, cycles, stops.length);
    return true;
  }

  /// The wire body: each cycle in the journal's own storage form, which is
  /// snake_case and leaves out what a cycle does not hold.
  Map<String, Object> journalBody(
    List<PodLoopCycle> cycles,
    List<PodLoopStopRecord> stops,
  ) => {
    'cycles': [for (final cycle in cycles) cycle.toJson()],
    'stops': [for (final stop in stops) stop.toJson()],
  };

  Future<void> _markAccepted(
    PodStore store,
    List<PodLoopCycle> cycles,
    int stopCount,
  ) async {
    if (cycles.isNotEmpty) {
      await store.markLoopCyclesPushed(cycles.last.at);
    }
    await store.dropLoopStops(stopCount);
  }
}
