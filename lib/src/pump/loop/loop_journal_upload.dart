part of '../pod_store.dart';

/// One time the automation switched itself back to the basal schedule.
///
/// [PodStore.loopStop] answers only the latest cause and is cleared when the
/// user engages again, so each stop is also queued as one of these until the
/// account holds it ([LoopJournalSync]).
class PodLoopStopRecord {
  const PodLoopStopRecord({required this.at, required this.cause});

  factory PodLoopStopRecord.fromJson(Map<String, dynamic> json) =>
      PodLoopStopRecord(
        at: DateTime.fromMillisecondsSinceEpoch((json['at'] as num).toInt()),
        cause: PodLoopStop.values.firstWhere(
          (entry) => entry.name == json['cause'],
          orElse: () => PodLoopStop.podUnreachable,
        ),
      );

  final DateTime at;
  final PodLoopStop cause;

  Map<String, dynamic> toJson() => {
    'at': at.millisecondsSinceEpoch,
    'cause': cause.name,
  };
}

/// What of the automation journal the account already holds.
///
/// Neither key is cleared by [PodStore.forgetPod]: the journal rolls over and
/// goes with the pod, so the mark is what keeps the next pod's cycles from being
/// mistaken for sent ones or the old ones from being sent again, and a stop not
/// yet accepted must survive the pod change it often comes right before.
extension PodLoopJournalUpload on PodStore {
  static const _kPushedUntil = 'pod.loop.pushed_until';
  static const _kPendingStops = 'pod.loop.pending_stops';

  /// Stops kept while the account cannot be reached. Far more than the
  /// automation can produce between two pushes; the oldest go first.
  static const int _maxPendingStops = 100;

  /// Cycles newer than the newest one the account accepted, oldest first.
  List<PodLoopCycle> get unpushedLoopCycles {
    final pushedUntil = int.tryParse(_cache[_kPushedUntil] ?? '') ?? 0;
    return [
      for (final cycle in loopCycles.reversed)
        if (cycle.at.millisecondsSinceEpoch > pushedUntil) cycle,
    ];
  }

  Future<void> markLoopCyclesPushed(DateTime until) =>
      _set(_kPushedUntil, '${until.millisecondsSinceEpoch}');

  /// Stops the account does not hold yet, oldest first.
  List<PodLoopStopRecord> get pendingLoopStops {
    final encoded = _cache[_kPendingStops];
    if (encoded == null || encoded.isEmpty) {
      return const [];
    }
    try {
      return [
        for (final entry in jsonDecode(encoded) as List<dynamic>)
          PodLoopStopRecord.fromJson(entry as Map<String, dynamic>),
      ];
    } on FormatException {
      return const [];
    }
  }

  /// Drops the [count] oldest stops, the ones the account just accepted.
  Future<void> dropLoopStops(int count) =>
      _saveLoopStops(pendingLoopStops.skip(count).toList());

  Future<void> _queueLoopStop(PodLoopStop cause, DateTime at) {
    final queued = [
      ...pendingLoopStops,
      PodLoopStopRecord(at: at, cause: cause),
    ];
    final overflow = queued.length - _maxPendingStops;
    return _saveLoopStops(overflow > 0 ? queued.sublist(overflow) : queued);
  }

  Future<void> _saveLoopStops(List<PodLoopStopRecord> stops) => _set(
    _kPendingStops,
    jsonEncode([for (final stop in stops) stop.toJson()]),
  );
}
