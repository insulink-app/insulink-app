// The context is optional UI feedback (logout alert) threaded to the leaf
// RequestReset.reset, which itself guards `mounted` — so forwarding a stale
// context through these retry/refresh gaps is harmless.
// ignore_for_file: use_build_context_synchronously
import 'dart:convert';
import 'dart:developer' as developer;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart';
import 'package:insulink/src/config/environment_options.dart';
import 'package:insulink/src/request/request_refresh.dart';
import 'package:insulink/src/request/request_reset.dart';
import 'package:insulink/src/request/server_reachability.dart';
import 'package:insulink/src/request/upload_packing.dart';
import 'package:insulink/src/request/upload_progress_request.dart';

class Request {
  final String url;
  final String path;
  final String method;
  final Map<String, String> headers;
  final Map<String, Object> body;

  /// How long one attempt may take. Most requests keep the default; a meal
  /// photo estimate waits on the model and gets longer.
  final Duration timeout;

  /// Completing it drops the request on the spot, whatever stage it is at,
  /// and nothing is retried after that. Only a POST takes one.
  final Future<void>? abortTrigger;

  /// Told the share of the body sent so far, for a large upload's progress
  /// bar ([UploadProgressRequest]). Only a POST takes one.
  final void Function(double sent)? onUploadProgress;
  static final RequestRefresh _refresh = RequestRefresh();
  // 10s, not 5: a backgrounded device's radio is asleep, so a cold DNS+TLS
  // handshake on the first request after idle often needs more than 5s.
  static const int _timeout = 10;
  static const int _maxRetries = 3;

  /// The only endpoints that work without a session. Everything else is not even
  /// attempted without one (guest mode): the reply would be a 403, and that
  /// clears the session and sends the user back to the sign-in page.
  static const _publicPaths = {"/signin/", "/signup/", _refreshPath};
  static const String _refreshPath = "/refresh/";

  /// How often one request may refresh the session and go out again. A server
  /// that keeps answering 417 right after a successful refresh would otherwise
  /// be asked without end.
  static const int _maxRefreshes = 2;
  int _retries = 0;
  int _refreshes = 0;

  /// Whether [abortTrigger] dropped the last attempt, which is never retried.
  bool _aborted = false;

  /// The last transport-level exception (no HTTP response), so a caller logging
  /// a null status can show WHY instead of just "status null". Cleared on a
  /// successful response.
  String? lastError;

  Request.get({
    required String url,
    this.headers = const {},
    this.body = const {},
    this.timeout = const Duration(seconds: _timeout),
  }) : url = "https://${EnvironmentOptions.environment.endpoint}/v1$url",
       path = url,
       method = "GET",
       abortTrigger = null,
       onUploadProgress = null;

  Request.post({
    required String url,
    this.headers = const {},
    this.body = const {},
    this.timeout = const Duration(seconds: _timeout),
    this.abortTrigger,
    this.onUploadProgress,
  }) : url = "https://${EnvironmentOptions.environment.endpoint}/v1$url",
       path = url,
       method = "POST";

  Future<Response?> send(BuildContext? context) async {
    Map<String, String> headers = Map.from(this.headers);
    headers["Content-Type"] = "application/json; charset=UTF-8";
    const storage = FlutterSecureStorage();
    String authenticationToken =
        await storage.read(key: "authentication_token") ?? "";
    if (authenticationToken != "") {
      headers["Authorization"] = "Bearer $authenticationToken";
    } else if (!_publicPaths.contains(path)) {
      lastError = "no account";
      return null;
    }
    var response = await generateResponse(headers);
    return processResponse(context, response, headers);
  }

  Future<Response?> processResponse(
    BuildContext? context,
    Response? response,
    Map<String, String> headers,
  ) async {
    if (response == null && !_aborted && _retries < _maxRetries) {
      _retries += 1;
      await Future.delayed(Duration(milliseconds: 500 * _retries));
      var retried = await generateResponse(headers);
      return processResponse(context, retried, headers);
    }
    if (response?.statusCode == 403) {
      await RequestReset().reset(context);
      return response;
    }
    if (response?.statusCode == 417 && _mayRefresh) {
      _refreshes += 1;
      var refreshResult = await _refresh.refresh(context);
      if (refreshResult == true) {
        return await send(context);
      }
      return response;
    }
    return response;
  }

  /// Whether a 417 is answered with a refresh and a retry. Never for the
  /// refresh call itself: it runs inside the shared refresh, so refreshing
  /// from it would wait on its own outcome and stall every request behind it.
  bool get _mayRefresh => path != _refreshPath && _refreshes < _maxRefreshes;

  Future<Response?> generateResponse(Map<String, String> headers) async {
    if (method == "GET") {
      try {
        final response = await get(
          Uri.parse(url),
          headers: headers,
        ).timeout(timeout);
        _logRequest(method: method, headers: headers, response: response);
        _reached(response);
        return response;
      } catch (exception) {
        _logRequest(method: method, headers: headers, exception: exception);
        _failed(exception);
        return null;
      }
    } else if (method == "POST") {
      try {
        Map<String, Object> body = Map.from(this.body);
        final response = await _post(
          headers,
          jsonEncode(body),
        ).timeout(timeout);
        _logRequest(
          method: method,
          headers: headers,
          body: body,
          response: response,
        );
        _reached(response);
        return response;
      } catch (exception) {
        _aborted = exception is RequestAbortedException;
        _logRequest(
          method: method,
          headers: headers,
          body: body,
          exception: exception,
        );
        _failed(exception);
        return null;
      }
    } else {
      throw UnsupportedError("Unsupported HTTP method: $method");
    }
  }

  void _reached(Response response) {
    lastError = null;
    ServerReachability.shared.record(response.statusCode);
    UploadPacking.shared.record(response.headers);
  }

  /// A dropped [abortTrigger] attempt says nothing about the server.
  void _failed(Object exception) {
    lastError = exception.toString();
    if (!_aborted) {
      ServerReachability.shared.record(null);
    }
  }

  /// The POST, sent so that [abortTrigger] can drop it when there is one and
  /// [onUploadProgress] hears how much of it left. A large body goes out packed
  /// when the server offers it ([UploadPacking]).
  Future<Response> _post(Map<String, String> plainHeaders, String text) async {
    final plain = utf8.encode(text);
    final packed = await UploadPacking.shared.pack(plain);
    final body = packed ?? plain;
    final headers = {
      ...plainHeaders,
      if (packed != null) 'Content-Encoding': 'gzip',
    };
    final trigger = abortTrigger;
    final progress = onUploadProgress;
    if (trigger == null && progress == null) {
      return post(Uri.parse(url), headers: headers, body: body);
    }
    final BaseRequest request = progress == null
        ? (AbortableRequest('POST', Uri.parse(url), abortTrigger: trigger)
            ..bodyBytes = body)
        : UploadProgressRequest(
            Uri.parse(url),
            body,
            onProgress: progress,
            abortTrigger: trigger,
          );
    request.headers.addAll(headers);
    final client = Client();
    try {
      return await Response.fromStream(await client.send(request));
    } finally {
      client.close();
    }
  }

  void _logRequest({
    required String method,
    required Map<String, dynamic> headers,
    Map<String, Object>? body,
    Response? response,
    Object? exception,
  }) {
    if (!kDebugMode) {
      return;
    }
    final sanitizedHeaders = Map<String, dynamic>.from(headers);
    if (sanitizedHeaders.containsKey("Authorization")) {
      sanitizedHeaders["Authorization"] = "Bearer [REDACTED]";
    }
    final buffer = StringBuffer();
    buffer.write("");
    buffer.writeln("┌─────────────────────────────────────────");
    buffer.writeln("│ $method $url");
    buffer.writeln("├─ Headers");
    sanitizedHeaders.forEach((k, v) => buffer.writeln("│   $k: $v"));
    if (body != null && body.isNotEmpty) {
      buffer.writeln("├─ Body");
      buffer.writeln("│   ${jsonEncode(body)}");
    }
    if (exception != null) {
      buffer.writeln("├─ Exception");
      buffer.writeln("│   $exception");
    }
    if (response != null) {
      buffer.writeln("├─ Response [${response.statusCode}]");
      buffer.writeln("│   ${response.body}");
    }
    buffer.writeln("└─────────────────────────────────────────");
    developer.log(buffer.toString(), name: "Request");
  }
}
