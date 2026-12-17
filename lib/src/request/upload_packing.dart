import 'dart:io';

import 'package:flutter/foundation.dart';

/// Packs large request bodies with gzip, for a server that offers it. Made for
/// the meal photos: base64 makes them a third larger, and gzip takes nearly
/// all of that back without touching the JPEGs.
///
/// The offer is the `Accept-Encoding` header on the server's replies
/// (`insulink-api` `GzipRequestFilter`). Until one was seen, bodies go out
/// plain, so an older server keeps working.
// ponytail: the offer is per isolate and starts over with the app, so the very
// first request may go out plain.
class UploadPacking {
  UploadPacking();

  static final UploadPacking shared = UploadPacking();

  /// Below this, packing costs more time than it saves.
  static const minimumBytes = 100 * 1024;

  bool _offered = false;

  /// Takes the offer, or its absence, from a reply's [headers].
  void record(Map<String, String> headers) {
    _offered = headers['accept-encoding']?.contains('gzip') ?? false;
  }

  /// [body] packed on another isolate, or null when it is to go out as it is.
  /// The browser has no gzip of `dart:io`.
  Future<Uint8List?> pack(Uint8List body) async {
    if (kIsWeb || !_offered || body.length < minimumBytes) {
      return null;
    }
    return compute(_gzip, body);
  }

  static Uint8List _gzip(Uint8List body) =>
      Uint8List.fromList(gzip.encode(body));
}
