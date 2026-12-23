import 'dart:convert';
import 'dart:io';

/// Taps on "Taken" in a reminder, waiting for the app to book them.
///
/// The tap runs in the bare isolate the notification plugin spawns, which has
/// no secure storage (see `trainingNotificationAction`), so it only appends a
/// line to a plain file. Its path travels in the reminder's payload.
class MedicationTakenInbox {
  const MedicationTakenInbox(this.path);

  /// The inbox of this app install; call only where plugins work.
  factory MedicationTakenInbox.shared() =>
      MedicationTakenInbox('${Directory.systemTemp.path}/medication_taken.log');

  final String path;

  /// Synchronous, so it is done before the isolate is torn down.
  void record(List<String> doseKeys, DateTime at) {
    File(path).writeAsStringSync(
      '${jsonEncode({'keys': doseKeys, 'at': at.millisecondsSinceEpoch})}\n',
      mode: FileMode.append,
      flush: true,
    );
  }

  /// Every tapped dose key with its time.
  Map<String, int> read() {
    final file = File(path);
    if (!file.existsSync()) {
      return {};
    }
    return {for (final line in file.readAsLinesSync()) ..._parse(line)};
  }

  Map<String, int> _parse(String line) {
    try {
      final json = jsonDecode(line) as Map<String, dynamic>;
      return {
        for (final key in json['keys'] as List)
          key as String: json['at'] as int,
      };
    } on FormatException {
      return {};
    }
  }

  void clear() {
    final file = File(path);
    if (file.existsSync()) {
      file.deleteSync();
    }
  }
}
