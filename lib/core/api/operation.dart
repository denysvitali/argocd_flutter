/// Argo CD 3.6.7 REST contract. Only these routes can receive a session token.
enum Op {
  accounts('Accounts', 'GET', '/api/v1/account'),
  canI(
    'Check permission',
    'GET',
    '/api/v1/account/can-i/{resource}/{action}/{subresource}',
  ),
  password('Change password', 'PUT', '/api/v1/account/password'),
  account('Account details', 'GET', '/api/v1/account/{name}'),
  createToken('Create account token', 'POST', '/api/v1/account/{name}/token'),
  deleteToken(
    'Revoke account token',
    'DELETE',
    '/api/v1/account/{name}/token/{id}',
  ),
  apps('Applications', 'GET', '/api/v1/applications'),
  createApp('New application', 'POST', '/api/v1/applications'),
  localManifests(
    'Render local archive',
    'POST',
    '/api/v1/applications/manifestsWithFiles',
  ),
  serverDiff(
    'Server-side diff',
    'GET',
    '/api/v1/applications/{appName}/server-side-diff',
  ),
  updateApp(
    'Edit application',
    'PUT',
    '/api/v1/applications/{application.metadata.name}',
  ),
  managed(
    'Managed resources',
    'GET',
    '/api/v1/applications/{applicationName}/managed-resources',
  ),
  tree(
    'Resource tree',
    'GET',
    '/api/v1/applications/{applicationName}/resource-tree',
  ),
  app('Application details', 'GET', '/api/v1/applications/{name}'),
  deleteApp('Delete application', 'DELETE', '/api/v1/applications/{name}'),
  patchApp('Patch application', 'PATCH', '/api/v1/applications/{name}'),
  appEvents('Events', 'GET', '/api/v1/applications/{name}/events'),
  appLinks('Application links', 'GET', '/api/v1/applications/{name}/links'),
  logs('Logs', 'GET', '/api/v1/applications/{name}/logs'),
  manifests(
    'Generated manifests',
    'GET',
    '/api/v1/applications/{name}/manifests',
  ),
  terminate(
    'Stop operation',
    'DELETE',
    '/api/v1/applications/{name}/operation',
  ),
  podLogs('Pod logs', 'GET', '/api/v1/applications/{name}/pods/{podName}/logs'),
  resource('Live resource', 'GET', '/api/v1/applications/{name}/resource'),
  patchResource(
    'Patch resource',
    'POST',
    '/api/v1/applications/{name}/resource',
  ),
  deleteResource(
    'Delete resource',
    'DELETE',
    '/api/v1/applications/{name}/resource',
  ),
  actions(
    'Resource actions',
    'GET',
    '/api/v1/applications/{name}/resource/actions',
  ),
  runAction(
    'Run action (legacy)',
    'POST',
    '/api/v1/applications/{name}/resource/actions',
  ),
  runActionV2(
    'Run action',
    'POST',
    '/api/v1/applications/{name}/resource/actions/v2',
  ),
  resourceLinks(
    'Resource links',
    'GET',
    '/api/v1/applications/{name}/resource/links',
  ),
  chart(
    'Chart details',
    'GET',
    '/api/v1/applications/{name}/revisions/{revision}/chartdetails',
  ),
  revision(
    'Commit details',
    'GET',
    '/api/v1/applications/{name}/revisions/{revision}/metadata',
  ),
  oci(
    'OCI metadata',
    'GET',
    '/api/v1/applications/{name}/revisions/{revision}/ocimetadata',
  ),
  rollback('Roll back', 'POST', '/api/v1/applications/{name}/rollback'),
  spec('Edit specification', 'PUT', '/api/v1/applications/{name}/spec'),
  sync('Sync', 'POST', '/api/v1/applications/{name}/sync'),
  appWindows('Sync windows', 'GET', '/api/v1/applications/{name}/syncwindows'),
  sets('Application sets', 'GET', '/api/v1/applicationsets'),
  createSet('New application set', 'POST', '/api/v1/applicationsets'),
  generateSet(
    'Preview generated applications',
    'POST',
    '/api/v1/applicationsets/generate',
  ),
  appSet('Application set details', 'GET', '/api/v1/applicationsets/{name}'),
  deleteSet(
    'Delete application set',
    'DELETE',
    '/api/v1/applicationsets/{name}',
  ),
  setEvents('Events', 'GET', '/api/v1/applicationsets/{name}/events'),
  setTree(
    'Resource tree',
    'GET',
    '/api/v1/applicationsets/{name}/resource-tree',
  ),
  certificates('Certificates', 'GET', '/api/v1/certificates'),
  addCertificate('Add certificates', 'POST', '/api/v1/certificates'),
  deleteCertificate('Remove certificate', 'DELETE', '/api/v1/certificates'),
  clusters('Clusters', 'GET', '/api/v1/clusters'),
  addCluster('Connect cluster', 'POST', '/api/v1/clusters'),
  cluster('Cluster details', 'GET', '/api/v1/clusters/{id.value}'),
  updateCluster('Edit cluster', 'PUT', '/api/v1/clusters/{id.value}'),
  deleteCluster('Disconnect cluster', 'DELETE', '/api/v1/clusters/{id.value}'),
  invalidate(
    'Refresh cluster cache',
    'POST',
    '/api/v1/clusters/{id.value}/invalidate-cache',
  ),
  rotate(
    'Rotate cluster token',
    'POST',
    '/api/v1/clusters/{id.value}/rotate-auth',
  ),
  keys('GPG keys', 'GET', '/api/v1/gpgkeys'),
  addKey('Import GPG key', 'POST', '/api/v1/gpgkeys'),
  deleteKey('Remove GPG key', 'DELETE', '/api/v1/gpgkeys'),
  key('GPG key details', 'GET', '/api/v1/gpgkeys/{keyID}'),
  services('Notification services', 'GET', '/api/v1/notifications/services'),
  templates('Notification templates', 'GET', '/api/v1/notifications/templates'),
  triggers('Notification triggers', 'GET', '/api/v1/notifications/triggers'),
  projects('Projects', 'GET', '/api/v1/projects'),
  createProject('New project', 'POST', '/api/v1/projects'),
  project('Project details', 'GET', '/api/v1/projects/{name}'),
  deleteProject('Delete project', 'DELETE', '/api/v1/projects/{name}'),
  projectDetails(
    'Effective project settings',
    'GET',
    '/api/v1/projects/{name}/detailed',
  ),
  projectEvents('Events', 'GET', '/api/v1/projects/{name}/events'),
  globalProjects(
    'Inherited projects',
    'GET',
    '/api/v1/projects/{name}/globalprojects',
  ),
  projectLinks('Project links', 'GET', '/api/v1/projects/{name}/links'),
  projectWindows('Sync windows', 'GET', '/api/v1/projects/{name}/syncwindows'),
  updateProject(
    'Edit project',
    'PUT',
    '/api/v1/projects/{project.metadata.name}',
  ),
  createRoleToken(
    'Create role token',
    'POST',
    '/api/v1/projects/{project}/roles/{role}/token',
  ),
  deleteRoleToken(
    'Revoke role token',
    'DELETE',
    '/api/v1/projects/{project}/roles/{role}/token/{iat}',
  ),
  credentials('Credential templates', 'GET', '/api/v1/repocreds'),
  addCredentials('Add credential template', 'POST', '/api/v1/repocreds'),
  updateCredentials(
    'Edit credential template',
    'PUT',
    '/api/v1/repocreds/{creds.url}',
  ),
  deleteCredentials(
    'Remove credential template',
    'DELETE',
    '/api/v1/repocreds/{url}',
  ),
  repos('Repositories', 'GET', '/api/v1/repositories'),
  addRepo('Connect repository', 'POST', '/api/v1/repositories'),
  updateRepo('Edit repository', 'PUT', '/api/v1/repositories/{repo.repo}'),
  repo('Repository details', 'GET', '/api/v1/repositories/{repo}'),
  deleteRepo('Disconnect repository', 'DELETE', '/api/v1/repositories/{repo}'),
  repoApps('Discover applications', 'GET', '/api/v1/repositories/{repo}/apps'),
  charts('Helm charts', 'GET', '/api/v1/repositories/{repo}/helmcharts'),
  tags('OCI tags', 'GET', '/api/v1/repositories/{repo}/oci-tags'),
  refs('Branches and tags', 'GET', '/api/v1/repositories/{repo}/refs'),
  validateRepo(
    'Test repository access',
    'POST',
    '/api/v1/repositories/{repo}/validate',
  ),
  sourceDetails(
    'Source details',
    'POST',
    '/api/v1/repositories/{source.repoURL}/appdetails',
  ),
  login('Sign in', 'POST', '/api/v1/session'),
  logout('Sign out', 'DELETE', '/api/v1/session'),
  userInfo('My account', 'GET', '/api/v1/session/userinfo'),
  settings('Server settings', 'GET', '/api/v1/settings'),
  plugins('Plugins', 'GET', '/api/v1/settings/plugins'),
  watchApps('Watch applications', 'GET', '/api/v1/stream/applications'),
  watchTree(
    'Watch resource tree',
    'GET',
    '/api/v1/stream/applications/{applicationName}/resource-tree',
  ),
  watchSets('Watch application sets', 'GET', '/api/v1/stream/applicationsets'),
  writeCredentials('Write credentials', 'GET', '/api/v1/write-repocreds'),
  addWriteCredentials(
    'Add write credentials',
    'POST',
    '/api/v1/write-repocreds',
  ),
  updateWriteCredentials(
    'Edit write credentials',
    'PUT',
    '/api/v1/write-repocreds/{creds.url}',
  ),
  deleteWriteCredentials(
    'Remove write credentials',
    'DELETE',
    '/api/v1/write-repocreds/{url}',
  ),
  writeRepos('Write repositories', 'GET', '/api/v1/write-repositories'),
  addWriteRepo(
    'Connect write repository',
    'POST',
    '/api/v1/write-repositories',
  ),
  updateWriteRepo(
    'Edit write repository',
    'PUT',
    '/api/v1/write-repositories/{repo.repo}',
  ),
  writeRepo(
    'Write repository details',
    'GET',
    '/api/v1/write-repositories/{repo}',
  ),
  deleteWriteRepo(
    'Disconnect write repository',
    'DELETE',
    '/api/v1/write-repositories/{repo}',
  ),
  validateWriteRepo(
    'Test write access',
    'POST',
    '/api/v1/write-repositories/{repo}/validate',
  ),
  version('Server version', 'GET', '/api/version');

  const Op(this.title, this.method, this.path);
  final String title;
  final String method;
  final String path;

  bool get watch => path.startsWith('/api/v1/stream/');
  bool get mutation =>
      method != 'GET' &&
      !const {
        Op.generateSet,
        Op.localManifests,
        Op.validateRepo,
        Op.validateWriteRepo,
        Op.sourceDetails,
      }.contains(this);
  bool get destructive => method == 'DELETE' || this == Op.rotate;

  Iterable<String> get variables =>
      RegExp(r'{([^}]+)}').allMatches(path).map((m) => m[1]!);
}

typedef Json = Map<String, dynamic>;

/// Arguments are raw values, including cluster and repository URLs. Encode each
/// path segment exactly once, then let Dio handle the remaining query values.
class ApiCall {
  const ApiCall(this.op, {this.args = const {}, this.body});
  final Op op;
  final Json args;
  final Object? body;

  String get path {
    var result = op.path;
    for (final key in op.variables) {
      final value = args[key]?.toString().trim() ?? '';
      if (value.isEmpty || value == '.' || value == '..') {
        throw FormatException('Invalid value for $key.');
      }
      result = result.replaceFirst('{$key}', Uri.encodeComponent(value));
    }
    return result;
  }

  Json get query =>
      Map.of(args)..removeWhere((key, _) => op.variables.contains(key));
}

/// Argo distinguishes the Application's namespace from the destination or
/// resource namespace. Some RPCs take it inside the body instead of the query.
ApiCall appCall(
  Op op,
  String qualifiedName, {
  Json query = const {},
  Json? data,
}) {
  final names = qualifiedName.split('/');
  final ns = names.length == 2 ? names.first : null;
  final inBody = const {
    Op.sync,
    Op.rollback,
    Op.patchApp,
    Op.runActionV2,
  }.contains(op);
  return ApiCall(
    op,
    args: {
      op.variables.first: names.last,
      if (ns != null && !inBody && op != Op.updateApp)
        (op == Op.appLinks ? 'namespace' : 'appNamespace'): ns,
      ...query,
    },
    body: inBody ? {...?data, 'appNamespace': ?ns} : data,
  );
}
