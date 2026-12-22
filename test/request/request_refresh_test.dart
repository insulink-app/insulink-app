import 'package:flutter_test/flutter_test.dart';
import 'package:insulink/src/request/request.dart';

import '../support/http_mock.dart';
import '../support/secure_storage_mock.dart';

/// 417 means refresh the session and retry, 403 means clear it. Neither may
/// leave a request waiting for good.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const expired = 417;
  const answerWithin = Duration(seconds: 5);
  late Map<String, String> storage;

  setUp(() {
    storage = installSecureStorageMock()
      ..addAll({'authentication_token': 'old', 'refresh_token': 'refresh'});
  });

  int sentTo(FakeHttp http, String path) =>
      http.sent.where((request) => request.path == path).length;

  test(
    'a refresh answered with 417 ends the request and keeps the session',
    () {
      final http = FakeHttp({})
        ..statuses['/glucose/history/'] = expired
        ..statuses['/refresh/'] = expired;
      return http.run(() async {
        final response = await Request.get(
          url: '/glucose/history/',
        ).send(null).timeout(answerWithin);
        expect(response?.statusCode, expired);
        expect(sentTo(http, '/refresh/'), 1);
        expect(storage['refresh_token'], 'refresh');
        final next = await Request.get(
          url: '/glucose/history/',
        ).send(null).timeout(answerWithin);
        expect(next?.statusCode, expired);
        expect(sentTo(http, '/refresh/'), 2);
      });
    },
  );

  test('a 417 after every successful refresh is retried a bounded number of '
      'times', () {
    final http = FakeHttp({
      '/refresh/': {
        'success': true,
        'authentication_token': 'new',
        'refresh_token': 'rotated',
      },
    })..statuses['/glucose/history/'] = expired;
    return http.run(() async {
      final response = await Request.get(
        url: '/glucose/history/',
      ).send(null).timeout(answerWithin);
      expect(response?.statusCode, expired);
      expect(sentTo(http, '/refresh/'), 2);
      expect(sentTo(http, '/glucose/history/'), 3);
      expect(storage['authentication_token'], 'new');
    });
  });

  test('a 417 followed by a working refresh still retries the request', () {
    final http = FakeHttp({
      '/refresh/': {
        'success': true,
        'authentication_token': 'new',
        'refresh_token': 'rotated',
      },
      '/glucose/history/': {'success': true},
    })..statusOnce['/glucose/history/'] = expired;
    return http.run(() async {
      final response = await Request.get(
        url: '/glucose/history/',
      ).send(null).timeout(answerWithin);
      expect(response?.statusCode, 200);
      expect(sentTo(http, '/refresh/'), 1);
      expect(storage['refresh_token'], 'rotated');
    });
  });
}
