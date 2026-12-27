import 'dart:async';

import 'package:argocd_flutter/core/models/app_session.dart';
import 'package:argocd_flutter/core/models/argo_application.dart';
import 'package:argocd_flutter/core/models/argo_project.dart';
import 'package:argocd_flutter/core/models/argo_resource_node.dart';
import 'package:argocd_flutter/core/utils/time_format.dart';
import 'package:flutter/foundation.dart';

import '../../platform_io.dart'
    if (dart.library.js_interop) '../../platform_stub.dart';
import '../api/operation.dart';
import 'argocd_api.dart';
import 'certificate_provider.dart';
import 'health_monitor.dart';
import 'session_storage.dart';
import 'sso_service.dart' as sso;

enum AppStage { booting, unauthenticated, authenticated }

class AppController extends ChangeNotifier {
  AppController({
    required SessionStorage storage,
    required ArgoCdApi api,
    required CertificateProvider certificateProvider,
    HealthMonitor? healthMonitor,
    Future<AppSession> Function(String serverUrl)? ssoSignIn,
  }) : _storage = storage,
       _api = api,
       _certificateProvider = certificateProvider,
       _healthMonitor = healthMonitor,
       _ssoSignIn = ssoSignIn ?? sso.signInWithSso,
       supportsSso = ssoSignIn != null || isAndroid;

  final bool supportsSso;

  final SessionStorage _storage;
  final ArgoCdApi _api;
  final CertificateProvider _certificateProvider;
  final HealthMonitor? _healthMonitor;
  final Future<AppSession> Function(String serverUrl) _ssoSignIn;

  HealthMonitor? get healthMonitor => _healthMonitor;

  AppStage _stage = AppStage.booting;
  AppStage get stage => _stage;

  bool _busy = false;
  bool get busy => _busy;

  bool _loadingApplications = false;
  bool get loadingApplications => _loadingApplications;

  bool _hasLoadedApplications = false;
  bool get hasLoadedApplications => _hasLoadedApplications;

  bool _loadingProjects = false;
  bool get loadingProjects => _loadingProjects;

  bool _hasLoadedProjects = false;
  bool get hasLoadedProjects => _hasLoadedProjects;

  DateTime? _lastRefreshedAt;
  DateTime? get lastRefreshedAt => _lastRefreshedAt;

  DateTime? _projectsRefreshedAt;
  DateTime? get projectsRefreshedAt => _projectsRefreshedAt;
  String? _applicationError;
  String? get applicationError => _applicationError;
  String? _projectError;
  String? get projectError => _projectError;
  int _appRequest = 0;
  int _projectRequest = 0;

  String? _errorMessage;
  String? get errorMessage => _errorMessage;

  AppSession? _session;
  AppSession? get session => _session;

  String _lastServerUrl = '';
  String get lastServerUrl => _lastServerUrl;

  String _lastUsername = '';
  String get lastUsername => _lastUsername;

  CertificateStatus? _certificateStatus;
  CertificateStatus? get certificateStatus => _certificateStatus;

  List<ArgoApplication> _applications = const <ArgoApplication>[];
  List<ArgoApplication> get applications => _applications;

  List<ArgoProject> _projects = const <ArgoProject>[];
  List<ArgoProject> get projects => _projects;

  Future<void>? _bootstrapFuture;
  Future<void> initialize() {
    return _bootstrapFuture ??= _initializeImpl();
  }

  Future<void> _initializeImpl() async {
    _certificateStatus = await _certificateProvider.getStatus();
    _lastServerUrl = await _storage.loadLastServerUrl() ?? '';
    _lastUsername = await _storage.loadLastUsername() ?? '';

    final storedSession = await _storage.loadSession();
    if (storedSession == null) {
      _stage = AppStage.unauthenticated;
      notifyListeners();
      return;
    }

    _session = storedSession;
    if (_lastServerUrl.isEmpty) _lastServerUrl = storedSession.serverUrl;
    _lastUsername = storedSession.username;
    _stage = AppStage.authenticated;
    _loadingApplications = true;
    notifyListeners();

    try {
      await Future.wait<void>(<Future<void>>[
        refreshApplications(showSpinner: false),
        _loadInitialProjects(),
      ]);
    } on Exception catch (error) {
      if (!identical(storedSession, _session)) return;
      if (error is! ArgoCdException ||
          (error.status != 401 && error.message != 'Unauthorized')) {
        // A connection failure or authorization denial does not expire a token.
        return;
      }
      _stage = AppStage.unauthenticated;
      _session = null;
      _applications = const <ArgoApplication>[];
      _projects = const <ArgoProject>[];
      await _storage.clearSession();
      _errorMessage = 'Saved session expired. Sign in again.';
      _loadingApplications = false;
      _loadingProjects = false;
      notifyListeners();
    }
  }

  Future<void> signIn({
    required String serverUrl,
    required String username,
    required String password,
  }) async {
    await _runBusyAction(() async {
      final normalizedServerUrl = serverUrl.trim();
      final normalizedUsername = username.trim();
      _errorMessage = null;
      await _storage.saveLastServerUrl(normalizedServerUrl);
      await _storage.saveLastUsername(normalizedUsername);
      _lastServerUrl = normalizedServerUrl;
      _lastUsername = normalizedUsername;

      await _api.verifyServer(normalizedServerUrl);
      final nextSession = await _api.signIn(
        serverUrl: normalizedServerUrl,
        username: normalizedUsername,
        password: password,
      );

      await _startSession(nextSession);
    });
  }

  Future<void> signInWithSso({required String serverUrl}) async {
    await _runBusyAction(() async {
      final url = serverUrl.trim();
      await _storage.saveLastServerUrl(url);
      _lastServerUrl = url;
      await _api.verifyServer(url);
      await _startSession(await _ssoSignIn(url));
    });
  }

  Future<void> _startSession(AppSession session) async {
    await _storage.saveSession(session);
    _session = session;
    _lastUsername = session.username;
    try {
      await Future.wait([
        refreshApplications(showSpinner: false),
        _loadInitialProjects(),
      ]);
    } on Exception catch (error) {
      if (error is ArgoCdException && error.status == 401) {
        _session = null;
        _projects = const [];
        await _storage.clearSession();
        rethrow;
      }
      // A valid account may have access only to other services.
    }
    if (!identical(session, _session)) return;
    _stage = AppStage.authenticated;
    _healthMonitor?.resume();
  }

  Future<void> _loadInitialProjects() async {
    try {
      await refreshProjects(showSpinner: false);
    } on Exception {
      // Project visibility is independent of application access.
    }
  }

  /// UI refresh failures are shown by the list that owns the request.
  Future<void> refreshFromUi({bool projects = false}) async {
    if (busy) return;
    try {
      await (projects ? refreshProjects() : refreshApplications());
    } on Exception {
      // applicationError or projectError includes the retry reason.
    }
  }

  Future<void> refreshApplications({bool showSpinner = true}) async {
    final session = _currentSession;

    if (showSpinner) {
      await _runBusyAction(() async {
        await _fetchApplications(session);
      });
      return;
    }

    await _fetchApplications(session);
  }

  Future<void> refreshProjects({bool showSpinner = true}) async {
    final session = _currentSession;

    if (showSpinner) {
      await _runBusyAction(() async {
        await _fetchProjects(session);
      });
      return;
    }

    await _fetchProjects(session);
  }

  Future<ArgoApplication> loadApplication(
    String applicationName, {
    bool refresh = false,
  }) async {
    final session = _currentSession;

    return _api.fetchApplication(session, applicationName, refresh: refresh);
  }

  Future<ArgoProject> loadProject(String projectName) async {
    final session = _currentSession;

    return _api.fetchProject(session, projectName);
  }

  Future<List<ArgoResourceNode>> loadResourceTree(
    String applicationName,
  ) async {
    final session = _currentSession;

    return _api.fetchResourceTree(session, applicationName);
  }

  Future<void> syncApplication(String applicationName) async {
    final session = _currentSession;

    await _runBusyAction(() async {
      await _api.syncApplication(session, applicationName);
      await _refreshAfterWrite(session);
    });
  }

  Future<void> rollbackApplication(
    String applicationName,
    int historyId,
  ) async {
    final session = _currentSession;

    await _runBusyAction(() async {
      await _api.rollbackApplication(session, applicationName, historyId);
      await _refreshAfterWrite(session);
    });
  }

  Future<void> deleteApplication(
    String applicationName, {
    bool cascade = true,
  }) async {
    final session = _currentSession;

    await _runBusyAction(() async {
      await _api.deleteApplication(session, applicationName, cascade: cascade);
      await _refreshAfterWrite(session);
    });
  }

  Future<void> deleteResource({
    required String applicationName,
    required String namespace,
    required String resourceName,
    required String kind,
    required String group,
    required String version,
    bool force = false,
  }) async {
    final session = _currentSession;

    await _runBusyAction(() async {
      await _api.deleteResource(
        session,
        applicationName: applicationName,
        namespace: namespace,
        resourceName: resourceName,
        kind: kind,
        group: group,
        version: version,
        force: force,
      );
      await _refreshAfterWrite(session);
    });
  }

  Future<String> fetchResourceLogs({
    required String applicationName,
    required String namespace,
    required String podName,
    String? containerName,
    int tailLines = 500,
  }) async {
    final session = _currentSession;

    return _api.fetchResourceLogs(
      session,
      applicationName: applicationName,
      namespace: namespace,
      podName: podName,
      containerName: containerName,
      tailLines: tailLines,
    );
  }

  Future<String> fetchResourceManifest({
    required String applicationName,
    required String namespace,
    required String resourceName,
    required String kind,
    required String group,
    required String version,
  }) async {
    final session = _currentSession;

    return _api.fetchResourceManifest(
      session,
      applicationName: applicationName,
      namespace: namespace,
      resourceName: resourceName,
      kind: kind,
      group: group,
      version: version,
    );
  }

  Future<List<ManagedResource>> fetchManagedResources(
    String applicationName,
  ) async {
    final session = _currentSession;
    return _api.fetchManagedResources(session, applicationName);
  }

  AppSession get _currentSession =>
      _session ?? (throw const ArgoCdException('Not signed in.'));

  ArgoOperations get _operations {
    final api = _api;
    if (api is ArgoOperations) return api as ArgoOperations;
    throw const ArgoCdException(
      'This connection does not support this operation.',
    );
  }

  Stream<Json> watch(ApiCall call) => _operations.watch(_currentSession, call);

  Future<Json> execute(ApiCall call) async {
    final session = _currentSession;
    if (!call.op.mutation) return _operations.execute(session, call);
    late final Json result;
    await _runBusyAction(() async {
      result = await _operations.execute(session, call);
      if (call.op.path.startsWith('/api/v1/applications')) {
        await _refreshAfterWrite(session);
      } else if (call.op.path.startsWith('/api/v1/projects')) {
        await _refreshAfterWrite(session, projects: true);
      }
    });
    return result;
  }

  Future<void> _refreshAfterWrite(
    AppSession session, {
    bool projects = false,
  }) async {
    if (!identical(_session, session)) return;
    try {
      await (projects ? _fetchProjects(session) : _fetchApplications(session));
    } on Exception {
      // Only retry the failed read. The write already succeeded.
    }
  }

  Future<void> _endRemoteSession(AppSession session) async {
    try {
      await _operations.execute(session, const ApiCall(Op.logout));
    } on Exception {
      // Offline sign-out must still clear local credentials.
    }
  }

  Future<void> signOut() async {
    if (_session case final session?) unawaited(_endRemoteSession(session));
    _appRequest++;
    _projectRequest++;
    _projectsRefreshedAt = null;
    _applicationError = null;
    _projectError = null;
    _session = null;
    _applications = const <ArgoApplication>[];
    _projects = const <ArgoProject>[];
    _errorMessage = null;
    _hasLoadedApplications = false;
    _loadingApplications = false;
    _hasLoadedProjects = false;
    _loadingProjects = false;
    _lastRefreshedAt = null;
    _stage = AppStage.unauthenticated;
    _healthMonitor?.reset();
    await _storage.clearSession();
    notifyListeners();
  }

  Future<void> updateServerUrl(String serverUrl) async {
    final normalizedServerUrl = serverUrl.trim();
    await _storage.saveLastServerUrl(normalizedServerUrl);
    _lastServerUrl = normalizedServerUrl;
    notifyListeners();
  }

  Future<void> testConnection([String? serverUrl]) async {
    final targetUrl = serverUrl?.trim().isNotEmpty == true
        ? serverUrl!.trim()
        : (_session?.serverUrl ?? _lastServerUrl);

    if (targetUrl.isEmpty) {
      throw const ArgoCdException('Enter a server URL first.');
    }

    await _runBusyAction(() async {
      await _api.verifyServer(targetUrl);
    });
  }

  void clearError() {
    if (_errorMessage == null) {
      return;
    }
    _errorMessage = null;
    notifyListeners();
  }

  Future<void> _runBusyAction(Future<void> Function() action) async {
    if (_busy) {
      throw const ArgoCdException('Another action is in progress.');
    }
    _busy = true;
    _errorMessage = null;
    notifyListeners();
    try {
      await action();
    } on ArgoCdException catch (error) {
      _errorMessage = error.message;
      rethrow;
    } on Exception {
      _errorMessage = 'Something went wrong while contacting ArgoCD.';
      rethrow;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<void> _fetchApplications(AppSession session) async {
    final request = ++_appRequest;
    _loadingApplications = true;
    notifyListeners();

    try {
      final result = await _api.fetchApplications(session);
      if (request != _appRequest) return;
      _applications = result;
      _hasLoadedApplications = true;
      _lastRefreshedAt = appClock();
      _applicationError = null;
      _healthMonitor?.processApplications(_applications);
    } on ArgoCdException catch (error) {
      if (request != _appRequest) return;
      _applicationError = error.message;
      rethrow;
    } on Exception {
      if (request != _appRequest) return;
      _applicationError = 'Failed to load applications.';
      rethrow;
    } finally {
      if (request == _appRequest) {
        _loadingApplications = false;
        notifyListeners();
      }
    }
  }

  Future<void> _fetchProjects(AppSession session) async {
    final request = ++_projectRequest;
    _loadingProjects = true;
    notifyListeners();

    try {
      final result = await _api.fetchProjects(session);
      if (request != _projectRequest) return;
      _projects = result;
      _hasLoadedProjects = true;
      _projectsRefreshedAt = appClock();
      _projectError = null;
    } on ArgoCdException catch (error) {
      if (request != _projectRequest) return;
      _projectError = error.message;
      rethrow;
    } on Exception {
      if (request != _projectRequest) return;
      _projectError = 'Failed to load projects.';
      rethrow;
    } finally {
      if (request == _projectRequest) {
        _loadingProjects = false;
        notifyListeners();
      }
    }
  }
}
