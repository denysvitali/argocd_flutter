import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:argocd_flutter/core/api/operation.dart';
import 'package:argocd_flutter/core/services/argocd_api.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'test_helpers.dart';

/// Exercise the production Dio transformer, request builder and decoders.
class _Adapter implements HttpClientAdapter {
  final requests = <RequestOptions>[];
  final replies = <String>[];
  int status = 200;
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? body,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    return ResponseBody.fromString(
      replies.removeAt(0),
      status,
      headers: {
        'content-type': ['application/json'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  late _Adapter adapter;
  late NetworkArgoCdApi api;
  setUp(() {
    adapter = _Adapter();
    api = NetworkArgoCdApi(adapter: () => adapter, watchAdapter: () => adapter);
  });

  test('Each API operation has a unique route and documented workflow', () {
    final docs = File('API.md').readAsStringSync();
    expect(Op.values, hasLength(106));
    expect(
      Op.values.map((op) => '${op.method} ${op.path}').toSet(),
      hasLength(Op.values.length),
    );
    for (final op in Op.values) {
      expect(docs, contains('`${op.method} ${op.path}`'));
      final call = ApiCall(
        op,
        args: {for (final variable in op.variables) variable: 'abc/def'},
      );
      expect(call.path, isNot(contains('{')));
      expect(call.query, isEmpty);
    }
  });

  test(
    'Sign in preserves server base path, uses session identity, only sends token after login',
    () async {
      adapter.replies.addAll(['{"token":"test"}', '{"username":"operator"}']);
      final session = await api.signIn(
        serverUrl: ' https://example.org/argo/ ',
        username: 'alice',
        password: 'demo',
      );
      expect(session.serverUrl, 'https://example.org/argo');
      expect(session.username, 'operator');
      expect(adapter.requests.first.uri.path, '/argo/api/v1/session');
      expect(
        adapter.requests.first.headers.containsKey('Authorization'),
        isFalse,
      );
      expect(adapter.requests.last.headers['Authorization'], 'Bearer test');
      expect(adapter.requests.last.uri.path, '/argo/api/v1/session/userinfo');
    },
  );

  test(
    'Preserves Application namespace and all sources independently of destination',
    () async {
      adapter.replies.add(
        jsonEncode({
          'metadata': {'namespace': 'argocd', 'name': 'demo'},
          'spec': {
            'destination': {'namespace': 'prod'},
            'sources': [
              {'repoURL': 'git'},
              {'repoURL': 'helm', 'chart': 'frontend'},
            ],
          },
        }),
      );
      final app = await api.fetchApplication(testSession, 'argocd/demo');
      expect(app.qualifiedName, 'argocd/demo');
      expect(app.namespace, 'prod');
      expect(app.sources.last.chart, 'frontend');
      expect(app.isOutOfSync, isFalse);
      expect(adapter.requests.single.queryParameters, {
        'appNamespace': 'argocd',
      });
    },
  );

  test('Rollback uses POST and never silently prunes', () async {
    adapter.replies.add('{}');
    await api.rollbackApplication(testSession, 'tools/payments', 3);
    final request = adapter.requests.single;
    expect(request.method, 'POST');
    expect(request.uri.path, '/api/v1/applications/payments/rollback');
    expect(jsonDecode(request.data as String), {
      'appNamespace': 'tools',
      'id': 3,
      'prune': false,
    });
    expect(request.queryParameters, isEmpty);
  });

  test('Server and repository URLs stay in a single path segment', () async {
    const url = 'https://example.org/a/b?ref=x&more=2';
    adapter.replies.add('{}');
    await api.execute(
      testSession,
      const ApiCall(Op.repo, args: {'repo': url, 'appProject': 'demo'}),
    );
    final uri = adapter.requests.single.uri;
    expect(uri.pathSegments.last, url);
    expect(uri.queryParameters, {'appProject': 'demo'});
    expect(
      () => const ApiCall(Op.repo, args: {'repo': '..'}).path,
      throwsFormatException,
    );
  });

  test('Scalar action bodies are JSON strings', () async {
    adapter.replies.add('{}');
    await api.execute(
      testSession,
      const ApiCall(
        Op.runAction,
        args: {'name': 'demo', 'kind': 'Deployment'},
        body: 'restart',
      ),
    );
    expect(adapter.requests.single.data, '"restart"');
    expect(adapter.requests.single.queryParameters, {'kind': 'Deployment'});
  });

  test('Live watch unwraps gateway events in arrival order', () async {
    adapter.replies.add(
      '{"result":{"type":"ADDED"}}\n{"result":{"type":"MODIFIED"}}\n',
    );
    expect(await api.watch(testSession, const ApiCall(Op.watchApps)).toList(), [
      {'type': 'ADDED'},
      {'type': 'MODIFIED'},
    ]);
  });

  for (final (body, expected) in [
    ('{"result":{"content":"one"}}\n{"result":{"content":"two"}}', 'one\ntwo'),
    ('[{"result":{"content":"line"}},{"result":{"content":""}}]', 'line'),
    ('{"result":{"content":"single"}}', 'single'),
    ('{"result":{}}', ''),
  ]) {
    test('Decode logs $body', () async {
      adapter.replies.add(body);
      expect(
        await api.fetchResourceLogs(
          testSession,
          applicationName: 'demo',
          namespace: 'prod',
          podName: 'server',
        ),
        expected,
      );
    });
  }

  for (final (body, expected) in [
    ('{"error":"denied","message":"other"}', 'denied'),
    ('{"error":" ","message":"denied"}', 'denied'),
    ('{}', 'Request failed with HTTP 403.'),
  ]) {
    test('Report server error $body', () async {
      adapter.status = 403;
      adapter.replies.add(body);
      await expectLater(
        api.fetchApplications(testSession),
        throwsA(
          isA<ArgoCdException>()
              .having((e) => e.status, 'status', 403)
              .having((e) => e.toString(), 'message', expected),
        ),
      );
    });
  }
}
