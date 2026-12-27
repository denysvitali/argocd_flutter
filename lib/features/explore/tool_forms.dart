import 'dart:convert';

import 'package:argocd_flutter/core/api/operation.dart';
import 'package:argocd_flutter/core/utils/json_parsing.dart';
import 'package:crypto/crypto.dart';

const pretty = JsonEncoder.withIndent('  ');

enum InputKind { text, secret, document, archive, seconds }

class Field {
  const Field(
    this.label, {
    this.initial = '',
    this.optional = false,
    this.kind = InputKind.text,
    this.hint,
  });
  final String label;
  final String initial;
  final bool optional;
  final InputKind kind;
  final String? hint;
}

class ToolForm {
  const ToolForm(this.fields, this.submit, {this.help});
  final Map<String, Field> fields;
  final ApiCall Function(Json) submit;
  final String? help;
}

Json cleanManifest(Json source) {
  final metadata = Map.of(parseMap(source['metadata']))
    ..remove('managedFields');
  return {'metadata': metadata, 'spec': source['spec']};
}

/// Field names follow the API, while labels and defaults follow the task.
/// Editors start from a fresh read for replace operations.
ToolForm? formFor(ApiCall call, Json seed) {
  final op = call.op;
  final args = call.args;
  ApiCall send(Json fields) => ApiCall(op, args: args, body: fields);
  ToolForm document(
    Json initial, {
    String? help,
    ApiCall Function(Json)? build,
  }) => ToolForm(
    {
      'document': Field(
        'Definition (JSON)',
        kind: InputKind.document,
        initial: pretty.convert(initial),
      ),
    },
    (values) => (build ?? send)(parseMap(values['document'])),
    help: help,
  );
  const repository = Field(
    'Repository URL',
    hint: 'https://github.com/team/repo.git',
  );
  const path = Field('Path', initial: '.');
  const revision = Field('Target revision', initial: 'HEAD');
  const name = Field('Name');
  const tokenId = Field('Token ID');
  const ttl = Field(
    'Expires in seconds',
    kind: InputKind.seconds,
    initial: '86400',
  );
  const role = Field('Project role');
  const account = Field('Username', optional: true);
  const password = Field(
    'Password or access token',
    kind: InputKind.secret,
    optional: true,
  );
  switch (op) {
    case Op.createApp:
      return ToolForm(
        {
          'name': name,
          'project': Field(
            'Project',
            initial: parseString(seed['project'], fallback: 'default'),
          ),
          'repoURL': Field(
            repository.label,
            hint: repository.hint,
            initial: parseString(seed['repo']),
          ),
          'path': Field(
            path.label,
            initial: parseString(seed['path'], fallback: path.initial),
          ),
          'targetRevision': Field(
            revision.label,
            initial: parseString(seed['revision'], fallback: revision.initial),
          ),
          'server': Field(
            'Cluster URL',
            initial: parseString(
              seed['server'],
              fallback: 'https://kubernetes.default.svc',
            ),
          ),
          'namespace': const Field('Destination namespace', initial: 'default'),
        },
        (v) => send({
          'metadata': {'name': v['name']},
          'spec': {
            'project': v['project'],
            'source': {
              for (final k in ['repoURL', 'path', 'targetRevision']) k: v[k],
            },
            'destination': {'server': v['server'], 'namespace': v['namespace']},
          },
        }),
        help:
            'Deploy from Git. Review the diff before starting the first sync.',
      );
    case Op.createProject:
      return ToolForm(
        {
          'name': name,
          'description': const Field('Description', optional: true),
          'repo': repository,
          'server': const Field(
            'Allowed cluster URL',
            initial: 'https://kubernetes.default.svc',
          ),
          'namespace': const Field('Allowed namespace'),
        },
        (v) => send({
          'project': {
            'metadata': {'name': v['name']},
            'spec': {
              'description': v['description'] ?? '',
              'sourceRepos': [v['repo']],
              'destinations': [
                {'server': v['server'], 'namespace': v['namespace']},
              ],
            },
          },
        }),
        help:
            'Start with one source and destination. Add more in Edit project.',
      );
    case Op.spec:
      return document(parseMap(seed['spec']));
    case Op.updateProject:
    case Op.updateApp:
      return document(
        cleanManifest(seed),
        build: (v) {
          for (final key in ['name', 'namespace', 'resourceVersion']) {
            if (parseMap(v['metadata'])[key] !=
                parseMap(seed['metadata'])[key]) {
              throw const FormatException(
                'Keep the original name, namespace and resource version.',
              );
            }
          }
          return send(op == Op.updateProject ? {'project': v} : v);
        },
      );
    case Op.patchApp:
    case Op.patchResource:
      return document(
        {},
        help: 'JSON merge patch. A null value removes a field.',
        build: (v) {
          if (v.isEmpty) throw const FormatException('Enter a change first.');
          if (op == Op.patchApp) {
            return send({
              ...parseMap(call.body),
              'patchType': 'merge',
              'patch': jsonEncode(v),
            });
          }
          return ApiCall(
            op,
            args: {...args, 'patchType': 'application/merge-patch+json'},
            body: jsonEncode(v),
          );
        },
      );
    case Op.localManifests:
      return ToolForm(
        {
          'archive': const Field(
            'Base64 tar.gz archive',
            kind: InputKind.archive,
          ),
        },
        (v) {
          final bytes = base64Decode(
            parseString(v['archive']).replaceAll(RegExp(r'\s'), ''),
          );
          if (bytes.length < 2 || bytes[0] != 31 || bytes[1] != 139) {
            throw const FormatException('Expected a gzip archive.');
          }
          return ApiCall(
            op,
            body: [
              jsonEncode({
                'query': {
                  ...args,
                  'checksum': sha256.convert(bytes).toString(),
                },
              }),
              for (var i = 0; i < bytes.length; i += 65536)
                jsonEncode({
                  'chunk': {
                    'chunk': base64Encode(
                      bytes.sublist(i, (i + 65536).clamp(0, bytes.length)),
                    ),
                  },
                }),
            ].join('\n'),
          );
        },
        help:
            'Send a small local source archive to the repo server for rendering. Include only files you intend to upload.',
      );
    case Op.serverDiff:
      return ToolForm(
        {
          'targetManifests': const Field(
            'Target manifest (JSON)',
            kind: InputKind.document,
          ),
        },
        (v) => ApiCall(
          op,
          args: {
            ...args,
            'targetManifests': [jsonEncode(v['targetManifests'])],
          },
        ),
        help:
            'Compare a small, non-sensitive manifest. Argo CD sends it in the URL, which proxies may log.',
      );
    case Op.revision:
    case Op.chart:
    case Op.oci:
      return ToolForm({
        'revision': Field('Revision', initial: parseString(seed['revision'])),
      }, (v) => ApiCall(op, args: {...args, ...v}));
    case Op.createSet:
    case Op.generateSet:
      return document(
        seed.isEmpty
            ? {
                'metadata': {'name': ''},
                'spec': {
                  'generators': [
                    {
                      'list': {'elements': <Json>[]},
                    },
                  ],
                  'template': {
                    'metadata': {'name': '{{name}}'},
                    'spec': {
                      'project': 'default',
                      'source': {
                        'repoURL': '',
                        'path': '.',
                        'targetRevision': 'HEAD',
                      },
                      'destination': {
                        'server': 'https://kubernetes.default.svc',
                        'namespace': '{{name}}',
                      },
                    },
                  },
                },
              }
            : cleanManifest(seed),
        build: (v) => send(op == Op.generateSet ? {'applicationSet': v} : v),
        help: op == Op.generateSet
            ? 'Check which applications the generators produce without saving.'
            : 'Generators can create many applications. Check the template and destinations.',
      );
    case Op.canI:
      return ToolForm({
        'resource': const Field('Resource', initial: 'applications'),
        'action': const Field('Action', initial: 'sync'),
        'subresource': const Field('Object', hint: 'project/application'),
      }, (v) => ApiCall(op, args: v));
    case Op.password:
      return ToolForm({
        'currentPassword': const Field(
          'Your current password',
          kind: InputKind.secret,
        ),
        'newPassword': const Field('New password', kind: InputKind.secret),
      }, (v) => send({...args, ...v}));
    case Op.createRoleToken:
    case Op.createToken:
      return ToolForm(
        {
          if (op == Op.createRoleToken) 'role': role,
          'id': tokenId,
          'expiresIn': ttl,
        },
        (v) => ApiCall(
          op,
          args: {...args, if (v.containsKey('role')) 'role': v['role']},
          body: {...args, ...v},
        ),
        help: 'The token is displayed once. Store it securely.',
      );
    case Op.deleteToken:
    case Op.deleteRoleToken:
      return ToolForm({
        if (op == Op.deleteRoleToken) ...{
          'role': role,
          'iat': const Field(
            'Issued at (Unix seconds)',
            kind: InputKind.seconds,
          ),
        },
        'id': tokenId,
      }, (v) => ApiCall(op, args: {...args, ...v}));
    case Op.addRepo:
    case Op.addWriteRepo:
    case Op.addCredentials:
    case Op.addWriteCredentials:
      final template = op == Op.addCredentials || op == Op.addWriteCredentials;
      return ToolForm(
        {
          if (template)
            'url': const Field('Repository URL prefix')
          else
            'repo': repository,
          'username': account,
          'password': password,
        },
        (v) => send({'type': 'git', ...v}),
        help: template
            ? 'Credentials apply to matching repository URLs.'
            : 'Connect a Git repository. Leave credentials blank for public access or a matching template.',
      );
    case Op.updateRepo:
    case Op.updateWriteRepo:
    case Op.updateCredentials:
    case Op.updateWriteCredentials:
      final key = seed.containsKey('repo') ? 'repo' : 'url';
      return document(
        {
          for (final k in [key, 'name', 'type', 'project', 'username'])
            if (seed.containsKey(k)) k: seed[k],
        },
        help:
            'Full replacement. Include all options and re-enter private credentials. Omitted fields may be cleared.',
        build: (v) {
          if (v[key] != seed[key]) {
            throw const FormatException('Keep the original URL.');
          }
          return send(v);
        },
      );
    case Op.repoApps:
      return ToolForm({
        'revision': revision,
      }, (v) => ApiCall(op, args: {...args, ...v}));
    case Op.sourceDetails:
      return ToolForm(
        {'path': path, 'targetRevision': revision},
        (v) => send({
          'source': {'repoURL': args['source.repoURL'], ...v},
          if (seed['project'] != null) 'appProject': seed['project'],
        }),
      );
    case Op.addCluster:
      return ToolForm(
        {
          'name': name,
          'server': const Field('Kubernetes server URL'),
          'bearerToken': const Field('Bearer token', kind: InputKind.secret),
          'caData': const Field('Base64 CA certificate', optional: true),
        },
        (v) => send({
          'name': v['name'],
          'server': v['server'],
          'config': {
            'bearerToken': v['bearerToken'],
            if (v['caData'] != null) 'tlsClientConfig': {'caData': v['caData']},
          },
        }),
      );
    case Op.updateCluster:
      return ToolForm(
        {'name': Field('Cluster name', initial: parseString(seed['name']))},
        (v) => ApiCall(
          op,
          args: {
            ...args,
            'updatedFields': ['name'],
          },
          body: {'server': seed['server'], ...v},
        ),
        help:
            'Rename this connection. Check applications targeting the old name.',
      );
    case Op.addKey:
      return ToolForm({
        'keyData': const Field('Armored public key', kind: InputKind.archive),
      }, send);
    case Op.addCertificate:
      return ToolForm(
        {
          'serverName': const Field('Host name'),
          'certData': const Field('PEM certificate', kind: InputKind.archive),
        },
        (v) => send({
          'items': [
            {
              'serverName': v['serverName'],
              'certType': 'https',
              'certData': base64Encode(utf8.encode(parseString(v['certData']))),
            },
          ],
        }),
      );
    case Op.runActionV2:
      final params = parseList(seed['params']);
      if (params.isEmpty) return null;
      return ToolForm(
        {
          for (final dynamic p in params)
            parseString(parseMap(p)['name']): Field(
              parseString(parseMap(p)['name']),
            ),
        },
        (v) => send({
          ...parseMap(call.body),
          'resourceActionParameters': [
            for (final e in v.entries) {'name': e.key, 'value': e.value},
          ],
        }),
      );
    default:
      return null;
  }
}
