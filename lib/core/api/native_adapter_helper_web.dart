import 'dart:typed_data';

import 'package:dio/browser.dart';
import 'package:dio/dio.dart';
import 'package:http/browser_client.dart';
import 'package:http/http.dart' show AbortableRequest;

HttpClientAdapter createNativeAdapter() => BrowserHttpClientAdapter();

/// XHR buffers a long-lived watch until the server closes it. Use fetch's
/// readable stream for watches, keeping the usual Dio adapter for REST.
HttpClientAdapter createWatchAdapter() => _WatchAdapter();

class _WatchAdapter implements HttpClientAdapter {
  final _client = BrowserClient();

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? body,
    Future<void>? cancelFuture,
  ) async {
    final request = AbortableRequest(
      'GET',
      options.uri,
      abortTrigger: cancelFuture,
    )..headers['Authorization'] = options.headers['Authorization'].toString();
    final response = await _client
        .send(request)
        .timeout(const Duration(seconds: 20));
    return ResponseBody(
      response.stream.map(Uint8List.fromList),
      response.statusCode,
    );
  }

  @override
  void close({bool force = false}) => _client.close();
}
