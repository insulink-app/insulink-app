import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:insulink/src/request/upload_packing.dart';

void main() {
  final random = Random(1);
  final photo = Uint8List.fromList([
    for (var index = 0; index < 200 * 1024; index++) random.nextInt(256),
  ]);
  final body = utf8.encode(jsonEncode({'image': base64Encode(photo)}));
  const offer = {'accept-encoding': 'gzip'};

  test('a photo gets smaller and arrives byte for byte the same', () async {
    final packed = await (UploadPacking()..record(offer)).pack(body);
    expect(packed!.length, lessThan(body.length * 0.8));
    final arrived = jsonDecode(utf8.decode(gzip.decode(packed))) as Map;
    expect(base64Decode(arrived['image'] as String), photo);
  });

  test('a server that offers nothing gets the body plain', () async {
    expect(await UploadPacking().pack(body), isNull);
    final packing = UploadPacking()
      ..record(offer)
      ..record(const {});
    expect(await packing.pack(body), isNull);
  });

  test('a small body is left alone', () async {
    final packing = UploadPacking()..record(offer);
    expect(await packing.pack(Uint8List(100)), isNull);
  });
}
