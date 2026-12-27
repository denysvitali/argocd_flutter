import 'package:argocd_flutter/core/api/operation.dart';
import 'package:argocd_flutter/core/utils/json_parsing.dart';
import 'package:flutter/material.dart';

IconData toolIcon(Op op) => switch (op) {
  Op.appEvents || Op.projectEvents || Op.setEvents => Icons.history_rounded,
  Op.appWindows || Op.projectWindows => Icons.schedule_rounded,
  Op.appLinks || Op.projectLinks || Op.resourceLinks => Icons.link_rounded,
  Op.watchTree || Op.watchSets || Op.watchApps => Icons.sensors_rounded,
  Op.manifests || Op.localManifests => Icons.description_outlined,
  Op.revision || Op.oci || Op.chart || Op.refs => Icons.commit_rounded,
  Op.serverDiff => Icons.compare_arrows_rounded,
  Op.terminate => Icons.stop_circle_outlined,
  Op.invalidate => Icons.refresh_rounded,
  Op.createToken || Op.createRoleToken || Op.rotate => Icons.key_rounded,
  Op.actions || Op.runAction || Op.runActionV2 => Icons.bolt_rounded,
  Op.createApp ||
  Op.createSet ||
  Op.addRepo ||
  Op.addCluster ||
  Op.addKey ||
  Op.addCredentials ||
  Op.addCertificate ||
  Op.addWriteRepo ||
  Op.addWriteCredentials => Icons.add_circle_outline,
  _ =>
    op.destructive
        ? Icons.delete_outline
        : op.mutation
        ? Icons.edit_outlined
        : Icons.open_in_new_rounded,
};

List<ApiCall> applicationTools(String name, {bool running = false}) => [
  for (final op in [
    Op.appEvents,
    Op.appWindows,
    Op.appLinks,
    Op.manifests,
    Op.watchTree,
    Op.revision,
    Op.chart,
    Op.oci,
  ])
    appCall(op, name),
  ApiCall(Op.localManifests, args: appCall(Op.app, name).args),
  for (final op in [
    Op.serverDiff,
    Op.spec,
    Op.updateApp,
    Op.patchApp,
    if (running) Op.terminate,
  ])
    appCall(op, name),
];

List<ApiCall> projectTools(String name) => [
  const ApiCall(Op.createApp),
  for (final op in [
    Op.projectEvents,
    Op.projectWindows,
    Op.projectLinks,
    Op.projectDetails,
    Op.globalProjects,
    Op.updateProject,
    Op.createRoleToken,
    Op.deleteRoleToken,
    Op.deleteProject,
  ])
    ApiCall(op, args: {op.variables.first: name}),
];

List<ApiCall> resourceTools(String app, Json resource) => [
  appCall(Op.actions, app, query: resource),
  appCall(
    Op.appEvents,
    app,
    query: {
      'resourceNamespace': resource['namespace'],
      'resourceName': resource['resourceName'],
    },
  ),
  appCall(Op.resourceLinks, app, query: resource),
  appCall(Op.patchResource, app, query: resource),
];

const collectionTools = <Op, List<Op>>{
  Op.sets: [Op.createSet, Op.generateSet, Op.watchSets],
  Op.clusters: [Op.addCluster],
  Op.repos: [Op.addRepo],
  Op.credentials: [Op.addCredentials],
  Op.writeRepos: [Op.addWriteRepo],
  Op.writeCredentials: [Op.addWriteCredentials],
  Op.certificates: [Op.addCertificate],
  Op.keys: [Op.addKey],
};

/// Bind child actions to the selected record. Never infer a destination from
/// the visible label, which can be a friendly name instead of a server URL.
List<ApiCall> itemTools(ApiCall parent, Json item) {
  final metadata = parseMap(item['metadata']);
  final project = parseString(item['project']);
  final repo = parseString(item['repo']);
  List<ApiCall> bind(String id, List<Op> ops) => id.isEmpty
      ? []
      : [
          for (final op in ops) ApiCall(op, args: {op.variables.first: id}),
        ];
  switch (parent.op) {
    case Op.sets:
      return [
        for (final op in [
          Op.appSet,
          Op.setEvents,
          Op.setTree,
          Op.generateSet,
          Op.deleteSet,
        ])
          ApiCall(
            op,
            args: op == Op.generateSet
                ? {}
                : {
                    'name': metadata['name'],
                    'appsetNamespace': metadata['namespace'] ?? '',
                  },
          ),
      ];
    case Op.accounts:
      return bind(parseString(item['name']), [
        Op.account,
        Op.password,
        Op.createToken,
        Op.deleteToken,
      ]);
    case Op.repoApps:
      return [const ApiCall(Op.createApp)];
    case Op.clusters:
      return [
        const ApiCall(Op.createApp),
        ...bind(parseString(item['server']), [
          Op.cluster,
          Op.invalidate,
          Op.updateCluster,
          Op.rotate,
          Op.deleteCluster,
        ]),
      ];
    case Op.repos:
    case Op.writeRepos:
      final write = parent.op == Op.writeRepos;
      final ops = write
          ? [
              Op.writeRepo,
              Op.validateWriteRepo,
              Op.updateWriteRepo,
              Op.deleteWriteRepo,
            ]
          : [
              Op.repo,
              Op.refs,
              Op.charts,
              Op.tags,
              Op.repoApps,
              Op.sourceDetails,
              Op.validateRepo,
              Op.updateRepo,
              Op.deleteRepo,
            ];
      return [
        if (!write && (item['type'] ?? 'git') == 'git')
          const ApiCall(Op.createApp),
        for (final op in ops)
          ApiCall(
            op,
            args: {
              op.variables.first: repo,
              if (project.isNotEmpty &&
                  op.method != 'PUT' &&
                  op != Op.sourceDetails)
                (op.method == 'POST' ? 'project' : 'appProject'): project,
              if (op == Op.validateRepo || op == Op.validateWriteRepo)
                'type': item['type'] ?? 'git',
            },
            body: op == Op.validateRepo || op == Op.validateWriteRepo
                ? repo
                : null,
          ),
      ];
    case Op.credentials:
    case Op.writeCredentials:
      return bind(
        parseString(item['url']),
        parent.op == Op.credentials
            ? [Op.updateCredentials, Op.deleteCredentials]
            : [Op.updateWriteCredentials, Op.deleteWriteCredentials],
      );
    case Op.keys:
      return bind(parseString(item['keyID']), [Op.key, Op.deleteKey]);
    case Op.certificates:
      final host = parseString(item['serverName']);
      final type = parseString(item['certType']);
      if (host.isEmpty || host.contains(RegExp(r'[*?\\]')) || type.isEmpty) {
        return [];
      }
      return [
        ApiCall(
          Op.deleteCertificate,
          args: {
            'hostNamePattern': host,
            'certType': type,
            'certSubType': item['certSubType'] ?? '',
          },
        ),
      ];
    case Op.actions:
      if (item['disabled'] == true || parseString(item['name']).isEmpty) {
        return [];
      }
      return [
        ApiCall(
          Op.runActionV2,
          args: {'name': parent.args['name']},
          body: {...parent.args, 'action': item['name']},
        ),
        if (parseList(item['params']).isEmpty)
          ApiCall(Op.runAction, args: parent.args, body: item['name']),
      ];
    default:
      return [];
  }
}
