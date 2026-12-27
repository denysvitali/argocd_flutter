import 'package:argocd_flutter/core/utils/json_parsing.dart';

class ArgoApplication {
  const ArgoApplication({
    required this.name,
    required this.project,
    required this.namespace,
    required this.cluster,
    required this.repoUrl,
    required this.path,
    required this.targetRevision,
    required this.syncStatus,
    required this.healthStatus,
    required this.operationPhase,
    required this.operationMessage,
    required this.lastSyncedAt,
    required this.resources,
    required this.history,
    this.applicationNamespace = '',
    this.sources = const [],
    this.healthMessage,
    this.reconciledAt,
    this.conditions = const <ArgoCondition>[],
  });

  factory ArgoApplication.fromJson(Map<String, dynamic> json) {
    final metadata = parseMap(json['metadata']);
    final spec = parseMap(json['spec']);
    final destination = parseMap(spec['destination']);
    final sources = [
      if (parseMap(spec['source']).isNotEmpty)
        ArgoSource.fromJson(parseMap(spec['source'])),
      for (final dynamic item in parseList(spec['sources']))
        ArgoSource.fromJson(parseMap(item)),
    ];
    final source = sources.firstOrNull ?? ArgoSource.fromJson({});
    final status = parseMap(json['status']);
    final sync = parseMap(status['sync']);
    final health = parseMap(status['health']);
    final operationState = parseMap(status['operationState']);
    final history = parseList(status['history'])
        .map((dynamic item) => ArgoHistoryEntry.fromJson(parseMap(item)))
        .toList(growable: false);

    final ns = parseString(metadata['namespace']);
    final name = parseString(metadata['name'], fallback: 'Unknown');
    return ArgoApplication(
      name: name,
      applicationNamespace: ns,
      project: parseString(spec['project'], fallback: 'default'),
      namespace: parseString(destination['namespace'], fallback: 'default'),
      cluster: parseString(
        destination['server'],
        fallback: parseString(destination['name'], fallback: 'in-cluster'),
      ),
      sources: sources,
      repoUrl: source.repo,
      path: source.path,
      targetRevision: source.revision,
      syncStatus: parseString(sync['status'], fallback: 'Unknown'),
      healthStatus: parseString(health['status'], fallback: 'Unknown'),
      operationPhase: parseString(
        operationState['phase'],
        fallback: status['operationState'] == null ? 'Idle' : 'Unknown',
      ),
      operationMessage: parseString(operationState['message']),
      // When the last sync finished; falls back to the newest deployment.
      lastSyncedAt: _nonEmpty(
        parseString(
          operationState['finishedAt'],
          fallback: history.isEmpty || history.last.deployedAt == '-'
              ? ''
              : history.last.deployedAt,
        ),
      ),
      resources: parseList(status['resources'])
          .map((dynamic item) => ArgoResource.fromJson(parseMap(item)))
          .toList(growable: false),
      history: history,
      healthMessage: _nonEmpty(parseString(health['message'])),
      reconciledAt: _nonEmpty(parseString(status['reconciledAt'])),
      conditions: parseList(status['conditions'])
          .map((dynamic item) => ArgoCondition.fromJson(parseMap(item)))
          .toList(growable: false),
    );
  }

  final String name;

  /// Namespace containing the Application CR, independent of its destination.
  final String applicationNamespace;
  String get qualifiedName =>
      applicationNamespace.isEmpty ? name : '$applicationNamespace/$name';
  String get displayName =>
      applicationNamespace == 'argocd' ? name : qualifiedName;

  final String project;
  final String namespace;
  final String cluster;
  final List<ArgoSource> sources;
  final String repoUrl;
  final String path;
  final String targetRevision;
  final String syncStatus;
  final String healthStatus;
  final String operationPhase;
  final String? operationMessage;
  final String? lastSyncedAt;
  final List<ArgoResource> resources;
  final List<ArgoHistoryEntry> history;

  /// `status.health.message`; only some ArgoCD versions populate it.
  final String? healthMessage;

  /// When ArgoCD last compared live state with Git (`status.reconciledAt`).
  final String? reconciledAt;

  /// `status.conditions`: ComparisonError, SyncError, OrphanedResourceWarning…
  final List<ArgoCondition> conditions;

  bool get isOutOfSync => syncStatus.toLowerCase() == 'outofsync';
  bool get isHealthy => healthStatus.toLowerCase() == 'healthy';
  bool get hasOperationError {
    final phase = operationPhase.toLowerCase();
    return (phase == 'failed' || phase == 'error') &&
        operationMessage != null &&
        operationMessage!.isNotEmpty;
  }
}

class ArgoCondition {
  const ArgoCondition({
    required this.type,
    required this.message,
    this.lastTransitionTime,
  });

  factory ArgoCondition.fromJson(Map<String, dynamic> json) {
    return ArgoCondition(
      type: parseString(json['type'], fallback: 'Unknown'),
      message: parseString(json['message']),
      lastTransitionTime: _nonEmpty(parseString(json['lastTransitionTime'])),
    );
  }

  final String type;
  final String message;
  final String? lastTransitionTime;

  bool get isError => type.endsWith('Error');
  bool get isWarning => type.endsWith('Warning');
}

class ArgoResource {
  const ArgoResource({
    required this.kind,
    required this.name,
    required this.namespace,
    required this.group,
    required this.version,
    required this.status,
    required this.health,
    required this.healthMessage,
    this.hasHealth = true,
  });

  factory ArgoResource.fromJson(Map<String, dynamic> json) {
    final healthObj = parseMap(json['health']);
    return ArgoResource(
      kind: parseString(json['kind'], fallback: 'Resource'),
      name: parseString(json['name'], fallback: 'Unknown'),
      namespace: parseString(json['namespace'], fallback: '-'),
      group: parseString(json['group'], fallback: ''),
      version: parseString(json['version'], fallback: ''),
      status: parseString(json['status'], fallback: 'Unknown'),
      health: parseString(healthObj['status'], fallback: 'Unknown'),
      healthMessage: parseString(healthObj['message']),
      // ArgoCD omits `health` for kinds it doesn't assess (Namespace,
      // ConfigMap, AppProject…). That's not the same as reporting Unknown.
      hasHealth: json['health'] != null,
    );
  }

  final String kind;
  final String name;
  final String namespace;
  final String group;
  final String version;
  final String status;
  final String health;
  final String healthMessage;

  /// False when ArgoCD has no health check for this kind.
  final bool hasHealth;

  String get applicationKey =>
      namespace.isEmpty || namespace == '-' ? name : '$namespace/$name';

  ArgoApplication? childApplication(List<ArgoApplication> applications) {
    if (!isApplication) return null;
    ArgoApplication? unqualified;
    for (final app in applications) {
      if (app.qualifiedName == applicationKey) return app;
      if (app.applicationNamespace.isEmpty && app.name == name) {
        unqualified = app;
      }
    }
    return unqualified;
  }

  bool get isApplication =>
      kind == 'Application' && (group.isEmpty || group == 'argoproj.io');
}

class ArgoHistoryEntry {
  const ArgoHistoryEntry({
    required this.id,
    required this.revision,
    required this.deployedAt,
  });

  factory ArgoHistoryEntry.fromJson(Map<String, dynamic> json) {
    return ArgoHistoryEntry(
      id: int.tryParse(json['id']?.toString() ?? '') ?? 0,
      revision: parseString(json['revision'], fallback: '-'),
      deployedAt: parseString(json['deployedAt'], fallback: '-'),
    );
  }

  final int id;
  final String revision;
  final String deployedAt;
}

class ArgoSource {
  const ArgoSource(this.repo, this.path, this.revision, this.chart, this.ref);
  factory ArgoSource.fromJson(Map<String, dynamic> source) => ArgoSource(
    parseString(source['repoURL'], fallback: 'Unknown'),
    parseString(source['path'], fallback: '/'),
    parseString(source['targetRevision'], fallback: 'HEAD'),
    parseString(source['chart']),
    parseString(source['ref']),
  );
  final String repo;
  final String path;
  final String revision;
  final String chart;
  final String ref;
}

String? _nonEmpty(String value) => value.isEmpty ? null : value;
