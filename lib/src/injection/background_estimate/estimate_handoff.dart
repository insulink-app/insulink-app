import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_foreground_task/flutter_foreground_task.dart';

/// A meal photo estimate the UI hands to a service isolate, so the upload and
/// the wait survive the app being swiped away (`docs/ALARMS.md`, Estimating in
/// the background).
///
/// The photos go as files in the app's temp directory, which both isolates of
/// the one process resolve alike; only their paths and the run's id and
/// language travel through the plugin's key value store, where a freshly
/// started service finds them in `onStart` without a message that could arrive
/// before its handler is set.
class EstimateHandoff {
  const EstimateHandoff({
    required this.runId,
    required this.language,
    required this.photoPaths,
  });

  static const _key = 'meal_estimate_handoff';

  final String runId;
  final String language;
  final List<String> photoPaths;

  /// Writes [photos] next to each other and leaves the handoff for a service.
  static Future<EstimateHandoff> leave(
    String runId,
    String language,
    List<Uint8List> photos,
  ) async {
    final paths = [
      for (final (index, photo) in photos.indexed)
        (await File(
          '${Directory.systemTemp.path}/meal_photo_${runId}_$index.jpg',
        ).writeAsBytes(photo, flush: true)).path,
    ];
    final handoff = EstimateHandoff(
      runId: runId,
      language: language,
      photoPaths: paths,
    );
    await FlutterForegroundTask.saveData(key: _key, value: handoff._encode());
    return handoff;
  }

  /// The waiting handoff, removed so no second run takes it; null when none.
  static Future<EstimateHandoff?> take() async {
    final raw = await FlutterForegroundTask.getData<String>(key: _key);
    if (raw == null) {
      return null;
    }
    await FlutterForegroundTask.removeData(key: _key);
    return _decode(raw);
  }

  /// The photos as the server takes them; the files are gone afterwards.
  Future<List<String>> encodedPhotos() async {
    final encoded = <String>[];
    for (final path in photoPaths) {
      final file = File(path);
      encoded.add(base64Encode(await file.readAsBytes()));
      await file.delete();
    }
    return encoded;
  }

  /// Deletes the photos of a handoff no service took.
  Future<void> discard() async {
    for (final path in photoPaths) {
      await File(path).delete();
    }
  }

  String _encode() => jsonEncode({
    'run_id': runId,
    'language': language,
    'photo_paths': photoPaths,
  });

  /// Null for a malformed record, which must not start an estimate.
  static EstimateHandoff? _decode(String raw) {
    try {
      final json = jsonDecode(raw) as Map<String, dynamic>;
      return EstimateHandoff(
        runId: json['run_id'] as String,
        language: json['language'] as String,
        photoPaths: [
          for (final path in json['photo_paths'] as List) path as String,
        ],
      );
    } on Object {
      return null;
    }
  }
}
