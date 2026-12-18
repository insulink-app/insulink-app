import 'dart:async';
import 'dart:io';

import 'advisory_action.dart';

/// Wakes the service the moment a notification button lands a request.
///
/// The action-tap isolate is bare: it can only append a line to the hand-off
/// file ([AdvisoryActionStore]) and cannot message the service. Left to the
/// 30 s watchdog tick, a tapped bolus sat for up to half a minute before
/// anything happened. A file-system watch on the hand-off file's folder costs
/// nothing while idle and fires within milliseconds of the write.
///
/// The watchdog tick stays the fallback: a watch the platform does not support,
/// or one that failed, only costs promptness, never a request.
class AdvisoryRequestWatch {
  AdvisoryRequestWatch(this._onRequest, {File? file})
    : _file = file ?? File(const AdvisoryActionStore().requestFilePath);

  final void Function() _onRequest;
  final File _file;
  StreamSubscription<FileSystemEvent>? _subscription;

  /// Starts watching, once. Safe to call again.
  void start() {
    if (_subscription != null || !FileSystemEntity.isWatchSupported) {
      return;
    }
    _subscription = _file.parent
        .watch(events: FileSystemEvent.create | FileSystemEvent.modify)
        .where(_isRequestFile)
        .listen((_) => _onRequest(), onError: (_) => stop());
  }

  Future<void> stop() async {
    final subscription = _subscription;
    _subscription = null;
    await subscription?.cancel();
  }

  bool _isRequestFile(FileSystemEvent event) =>
      File(event.path).absolute.path == _file.absolute.path;
}
