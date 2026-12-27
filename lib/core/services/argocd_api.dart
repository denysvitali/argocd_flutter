import 'dart:async';
import 'dart:convert';

import 'package:argocd_flutter/core/models/app_session.dart';
import 'package:argocd_flutter/core/models/argo_application.dart';
import 'package:argocd_flutter/core/models/argo_project.dart';
import 'package:argocd_flutter/core/models/argo_resource_node.dart';
import 'package:dio/dio.dart';

import '../api/native_adapter_helper.dart'
    if (dart.library.js_interop) '../api/native_adapter_helper_web.dart';
import '../api/operation.dart';
import '../utils/json_parsing.dart';

abstract class ArgoCdApi {
  Future<void> verifyServer(String serverUrl);
  Future<AppSession> signIn({
    required String serverUrl,
    required String username,
    required String password,
  });
  Future<List<ArgoApplication>> fetchApplications(AppSession session);
  Future<List<ArgoProject>> fetchProjects(AppSession session);
  Future<ArgoApplication> fetchApplication(
    AppSession session,
    String applicationName, {
    bool refresh = false,
  });
  Future<ArgoProject> fetchProject(AppSession session, String projectName);
  Future<List<ArgoResourceNode>> fetchResourceTree(
    AppSession session,
    String applicationName,
  );
  Future<void> syncApplication(AppSession session, String applicationName);
  Future<void> rollbackApplication(
    AppSession session,
    String applicationName,
    int historyId,
  );
  Future<void> deleteApplication(
    AppSession session,
    String applicationName, {
    bool cascade = true,
  });
  Future<void> deleteResource(
    AppSession session, {
    required String applicationName,
    required String namespace,
    required String resourceName,
    required String kind,
    required String group,
    required String version,
    bool force = false,
  });
  Future<String> fetchResourceLogs(
    AppSession session, {
    required String applicationName,
    required String namespace,
    required String podName,
    String? containerName,
    int tailLines = 500,
  });
  Future<String> fetchResourceManifest(
    AppSession session, {
    required String applicationName,
    required String namespace,
    required String resourceName,
    required String kind,
    required String group,
    required String version,
  });
  Future<List<ManagedResource>> fetchManagedResources(
    AppSession session,
    String applicationName,
  );
}

class ManagedResource {
  const ManagedResource({
    required this.kind,
    required this.name,
    required this.namespace,
    required this.group,
    required this.targetState,
    required this.liveState,
    this.normalizedLiveState,
    this.predictedLiveState,
    this.modified,
  });

  final String kind;
  final String name;
  final String namespace;
  final String group;

  /// Raw rendered manifest from git — lacks server defaults, so never diff it
  /// directly against [liveState]; use [desiredForDiff]/[liveForDiff].
  final String? targetState;
  final String? liveState;

  /// Live state with ignoreDifferences/normalizers applied.
  final String? normalizedLiveState;

  /// What the live object would look like after a sync (target merged onto
  /// live, so server-populated fields cancel out). This is what ArgoCD's UI
  /// diffs against [normalizedLiveState].
  final String? predictedLiveState;

  /// ArgoCD's own verdict on whether this resource differs.
  final bool? modified;

  String? get desiredForDiff => _nonEmpty(predictedLiveState) ?? targetState;
  String? get liveForDiff => _nonEmpty(normalizedLiveState) ?? liveState;

  bool get hasDiff {
    if (modified != null) {
      return modified!;
    }
    final desired = desiredForDiff;
    final live = liveForDiff;
    if (desired == null || live == null) {
      return desired != live;
    }
    return !_sameJson(desired, live);
  }
}

String? _nonEmpty(String? value) =>
    value == null || value.isEmpty || value == 'null' ? null : value;

bool _sameJson(String a, String b) {
  try {
    return _deepEquals(jsonDecode(a), jsonDecode(b));
  } catch (_) {
    return a == b;
  }
}

bool _deepEquals(Object? a, Object? b) {
  if (a is Map && b is Map) {
    if (a.length != b.length) {
      return false;
    }
    for (final key in a.keys) {
      if (!b.containsKey(key) || !_deepEquals(a[key], b[key])) {
        return false;
      }
    }
    return true;
  }
  if (a is List && b is List) {
    if (a.length != b.length) {
      return false;
    }
    for (var i = 0; i < a.length; i++) {
      if (!_deepEquals(a[i], b[i])) {
        return false;
      }
    }
    return true;
  }
  return a == b;
}

abstract interface class ArgoOperations {
  Future<Json> execute(AppSession session, ApiCall call);
  Stream<Json> watch(AppSession session, ApiCall call);
}

class NetworkArgoCdApi implements ArgoCdApi, ArgoOperations {
  NetworkArgoCdApi({
    this.adapter = createNativeAdapter,
    this.watchAdapter = createWatchAdapter,
  });
  final HttpClientAdapter Function() watchAdapter;
  final HttpClientAdapter Function() adapter;

  @override
  Future<Json> execute(AppSession session, ApiCall call) async {
    final dio = _createDio(session.serverUrl, token: session.token);
    final logs = call.op == Op.logs || call.op == Op.podLogs;
    try {
      final response = await dio.request<dynamic>(
        call.path,
        queryParameters: call.query,
        // gRPC gateway expects a quoted JSON string for scalar body bindings.
        data: call.op == Op.localManifests || call.body == null
            ? call.body
            : jsonEncode(call.body),
        options: Options(
          method: call.op.method,
          responseType: logs ? ResponseType.plain : ResponseType.json,
        ),
      );
      _throwIfRequestFailed(response);
      if (logs) return {'content': _extractLogContent(response.data)};
      if (response.data == null || response.data == '') return {};
      if (response.data is! Json) {
        throw const ArgoCdException(
          'Expected an Argo CD response. Check the server URL.',
        );
      }
      return parseMap(response.data);
    } on DioException catch (error) {
      throw ArgoCdException(_formatDioError(error));
    } on FormatException {
      throw const ArgoCdException('Invalid response from Argo CD.');
    } finally {
      dio.close(force: true);
    }
  }

  @override
  Stream<Json> watch(AppSession session, ApiCall call) {
    if (!call.op.watch) throw ArgumentError('Expected a watch request.');
    final dio = _createDio(
      session.serverUrl,
      token: session.token,
      streaming: true,
    );
    final cancel = CancelToken();
    late final StreamController<Json> events;
    Future<void> start() async {
      try {
        final response = await dio.get<ResponseBody>(
          call.path,
          queryParameters: call.query,
          cancelToken: cancel,
          options: Options(
            responseType: ResponseType.stream,
            receiveTimeout: Duration.zero,
          ),
        );
        _throwIfRequestFailed(response);
        final lines = response.data!.stream
            .cast<List<int>>()
            .transform(utf8.decoder)
            .transform(const LineSplitter());
        await for (final line in lines) {
          if (line.trim().isEmpty) continue;
          final item = parseMap(jsonDecode(line));
          if (item['error'] != null) {
            throw ArgoCdException(
              _extractErrorMessage(parseMap(item['error'])) ?? 'Watch failed.',
            );
          }
          events.add(parseMap(item['result'] ?? item));
        }
      } catch (error) {
        if (!cancel.isCancelled) {
          events.addError(
            error is DioException
                ? ArgoCdException(_formatDioError(error))
                : error,
          );
        }
      } finally {
        dio.close(force: true);
        await events.close();
      }
    }

    events = StreamController<Json>(
      onListen: start,
      onCancel: () {
        cancel.cancel();
        dio.close(force: true);
      },
    );
    return events.stream;
  }

  AppSession _anonymous(String url) =>
      AppSession(serverUrl: url, username: '', token: '');

  @override
  Future<void> verifyServer(String serverUrl) async {
    await execute(_anonymous(serverUrl), const ApiCall(Op.version));
  }

  @override
  Future<AppSession> signIn({
    required String serverUrl,
    required String username,
    required String password,
  }) async {
    final body = await execute(
      _anonymous(serverUrl),
      ApiCall(Op.login, body: {'username': username, 'password': password}),
    );
    final token = parseString(body['token']);
    if (token.isEmpty) throw const ArgoCdException('Authentication failed.');
    final session = AppSession(
      serverUrl: _normalizedServerUrl(serverUrl),
      username: username,
      token: token,
    );
    try {
      final info = await execute(session, const ApiCall(Op.userInfo));
      return session.copyWith(
        username: parseString(info['username'], fallback: username),
      );
    } on ArgoCdException {
      return session;
    }
  }

  Future<List<T>> _list<T>(
    AppSession session,
    ApiCall call,
    T Function(Json) decode, {
    String key = 'items',
  }) async {
    final body = await execute(session, call);
    return parseList(
      body[key],
    ).map((dynamic item) => decode(parseMap(item))).toList(growable: false);
  }

  @override
  Future<List<ArgoApplication>> fetchApplications(AppSession session) =>
      _list(session, const ApiCall(Op.apps), ArgoApplication.fromJson);

  @override
  Future<List<ArgoProject>> fetchProjects(AppSession session) =>
      _list(session, const ApiCall(Op.projects), ArgoProject.fromJson);

  @override
  Future<ArgoApplication> fetchApplication(
    AppSession session,
    String applicationName, {
    bool refresh = false,
  }) async => ArgoApplication.fromJson(
    await execute(
      session,
      appCall(
        Op.app,
        applicationName,
        query: {if (refresh) 'refresh': 'normal'},
      ),
    ),
  );

  @override
  Future<ArgoProject> fetchProject(
    AppSession session,
    String projectName,
  ) async => ArgoProject.fromJson(
    await execute(session, ApiCall(Op.project, args: {'name': projectName})),
  );

  @override
  Future<List<ArgoResourceNode>> fetchResourceTree(
    AppSession session,
    String applicationName,
  ) => _list(
    session,
    appCall(Op.tree, applicationName),
    ArgoResourceNode.fromJson,
    key: 'nodes',
  );

  @override
  Future<void> syncApplication(
    AppSession session,
    String applicationName,
  ) async {
    await execute(session, appCall(Op.sync, applicationName));
  }

  @override
  Future<void> rollbackApplication(
    AppSession session,
    String applicationName,
    int historyId,
  ) async {
    await execute(
      session,
      appCall(
        Op.rollback,
        applicationName,
        data: {'id': historyId, 'prune': false},
      ),
    );
  }

  @override
  Future<void> deleteApplication(
    AppSession session,
    String applicationName, {
    bool cascade = true,
  }) async {
    await execute(
      session,
      appCall(Op.deleteApp, applicationName, query: {'cascade': cascade}),
    );
  }

  @override
  Future<void> deleteResource(
    AppSession session, {
    required String applicationName,
    required String namespace,
    required String resourceName,
    required String kind,
    required String group,
    required String version,
    bool force = false,
  }) async {
    await execute(
      session,
      appCall(
        Op.deleteResource,
        applicationName,
        query: {
          'namespace': namespace == '-' ? '' : namespace,
          'resourceName': resourceName,
          'kind': kind,
          'group': group,
          'version': version,
          'force': force,
        },
      ),
    );
  }

  @override
  Future<String> fetchResourceLogs(
    AppSession session, {
    required String applicationName,
    required String namespace,
    required String podName,
    String? containerName,
    int tailLines = 500,
  }) async {
    final args = {
      'namespace': namespace,
      'podName': podName,
      'tailLines': tailLines,
      'follow': false,
      if (containerName != null && containerName.trim().isNotEmpty)
        'container': containerName,
    };
    try {
      return parseString(
        (await execute(
          session,
          appCall(Op.logs, applicationName, query: args),
        ))['content'],
      );
    } on ArgoCdException catch (error) {
      if (error.status != 404) rethrow;
      return parseString(
        (await execute(
          session,
          appCall(Op.podLogs, applicationName, query: args),
        ))['content'],
      );
    }
  }

  @override
  Future<String> fetchResourceManifest(
    AppSession session, {
    required String applicationName,
    required String namespace,
    required String resourceName,
    required String kind,
    required String group,
    required String version,
  }) async {
    final ns = namespace == '-' ? '' : namespace;
    final args = {
      'namespace': ns,
      'kind': kind,
      'group': group,
      'version': version,
    };
    try {
      final managed = await execute(
        session,
        appCall(
          Op.managed,
          applicationName,
          query: {...args, 'name': resourceName},
        ),
      );
      for (final dynamic item in parseList(managed['items'])) {
        final map = parseMap(item);
        if (map['name'] == resourceName &&
            map['kind'] == kind &&
            parseString(map['namespace']) == ns &&
            parseString(map['group']) == group &&
            map['liveState'] != null) {
          return jsonEncode({
            'manifest': map['liveState'],
            'targetState':
                _nonEmpty(map['predictedLiveState'] as String?) ??
                map['targetState'],
            'liveState':
                _nonEmpty(map['normalizedLiveState'] as String?) ??
                map['liveState'],
          });
        }
      }
    } on ArgoCdException catch (e) {
      if (e.status != 403 && e.status != 404) rethrow;
    }
    return jsonEncode(
      await execute(
        session,
        appCall(
          Op.resource,
          applicationName,
          query: {...args, 'resourceName': resourceName},
        ),
      ),
    );
  }

  @override
  Future<List<ManagedResource>> fetchManagedResources(
    AppSession session,
    String applicationName,
  ) => _list(
    session,
    appCall(Op.managed, applicationName),
    (map) => ManagedResource(
      kind: parseString(map['kind'], fallback: 'Resource'),
      name: parseString(map['name'], fallback: 'Unknown'),
      namespace: parseString(map['namespace'], fallback: '-'),
      group: parseString(map['group'], fallback: ''),
      targetState: map['targetState'] as String?,
      liveState: map['liveState'] as String?,
      normalizedLiveState: map['normalizedLiveState'] as String?,
      predictedLiveState: map['predictedLiveState'] as String?,
      modified: map['modified'] is bool ? map['modified'] as bool : null,
    ),
  );
  Dio _createDio(String serverUrl, {String? token, bool streaming = false}) {
    final dio = Dio(
      BaseOptions(
        baseUrl: _normalizedServerUrl(serverUrl),
        connectTimeout: const Duration(seconds: 20),
        receiveTimeout: const Duration(seconds: 30),
        sendTimeout: const Duration(seconds: 20),
        validateStatus: (int? _) => true,
        contentType: 'application/json',
      ),
    );

    dio.httpClientAdapter = streaming ? watchAdapter() : adapter();
    dio.options.headers['User-Agent'] = 'ArgoCdFlutter/1.0';
    if (token != null && token.isNotEmpty) {
      dio.options.headers['Authorization'] = 'Bearer $token';
    }

    return dio;
  }

  void _throwIfRequestFailed(Response<dynamic> response) {
    final status = response.statusCode ?? 500;
    if (status < 200 || status >= 300) {
      final body = parseMap(response.data);
      throw ArgoCdException(
        _extractErrorMessage(body) ?? 'Request failed with HTTP $status.',
        status: status,
      );
    }
  }
}

class ArgoCdException implements Exception {
  const ArgoCdException(this.message, {this.status});
  final int? status;

  final String message;

  @override
  String toString() => message;
}

String _normalizedServerUrl(String serverUrl) {
  return serverUrl.trim().replaceFirst(RegExp(r'/$'), '');
}

String _formatDioError(DioException error) {
  final responseBody = parseMap(error.response?.data);
  final apiMessage = _extractErrorMessage(responseBody);
  if (apiMessage != null) {
    return apiMessage;
  }

  final message = error.message?.trim();
  if (message != null && message.isNotEmpty) {
    return message;
  }

  return 'Network request failed.';
}

String? _extractErrorMessage(Map<String, dynamic> body) {
  final fields = <String?>[
    body['error']?.toString(),
    body['message']?.toString(),
  ];

  for (final field in fields) {
    if (field != null && field.trim().isNotEmpty) {
      return field;
    }
  }

  return null;
}

String _extractLogContent(dynamic data) {
  if (data is String) {
    if (data.trimLeft().startsWith('[')) {
      return _extractLogContent(jsonDecode(data));
    }
    final lines = data
        .split('\n')
        .map((String line) => line.trim())
        .where((String line) => line.isNotEmpty)
        .map((String line) => _extractLogLineContent(jsonDecode(line)))
        .where((String line) => line.isNotEmpty)
        .toList(growable: false);
    return lines.join('\n');
  }

  if (data is List) {
    final lines = data
        .map((dynamic item) => _extractLogLineContent(item))
        .where((String line) => line.isNotEmpty)
        .toList(growable: false);
    return lines.join('\n');
  }

  final content = _extractLogLineContent(data);
  if (content.isNotEmpty) {
    return content;
  }

  throw const FormatException('Unexpected response format.');
}

String _extractLogLineContent(dynamic item) {
  final result = parseMap(parseMap(item)['result'] ?? item);
  final content = result['content'];
  if (content is String) {
    return content;
  }
  if (content != null) {
    return content.toString();
  }
  return '';
}
