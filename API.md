# Argo CD API map

The app targets the [3.6.7 Swagger contract](https://github.com/argoproj/argo-cd/blob/803c55c4f03d8800ec228b9c24dd302c23df2ec1/assets/swagger.json). Check your server’s [API docs](https://argo-cd.readthedocs.io/en/stable/developer-guide/api-docs/) for version differences. Argo CD enforces permissions. Explore loads only the section you open.

Open an item to find its related actions. Advanced editors accept JSON. Repository access tests use the repository URL without sending secrets in query strings. Live watches keep the most recent 50 events and require a proxy that forwards streaming responses. The client supports selected inputs for each workflow. It does not expose every optional Swagger parameter.

The application wizard creates a single Git source. Use Edit specification for multi-source configurations. Repository and credential creation use Git with optional basic credentials. Cluster editing changes the connection name. Certificate import accepts PEM. Local rendering accepts a small base64-encoded tar.gz, and server-side diff accepts one non-sensitive JSON manifest in the URL. Full repository and credential updates replace omitted fields, so supply all required settings and private values again.

On phones, Apps opens Applications. Select an item before opening More. Resource tools are on the manifest toolbar.

| Service operation | HTTP | Where to find it |
| --- | --- | --- |
| AccountService_ListAccounts | `GET /api/v1/account` | Explore → Accounts |
| AccountService_CanI | `GET /api/v1/account/can-i/{resource}/{action}/{subresource}` | Explore → Check permission |
| AccountService_UpdatePassword | `PUT /api/v1/account/password` | Explore → Accounts → Account → Change password |
| AccountService_GetAccount | `GET /api/v1/account/{name}` | Explore → Accounts → Account → Account details |
| AccountService_CreateToken | `POST /api/v1/account/{name}/token` | Explore → Accounts → Account → Create account token |
| AccountService_DeleteToken | `DELETE /api/v1/account/{name}/token/{id}` | Explore → Accounts → Account → Revoke account token |
| ApplicationService_List | `GET /api/v1/applications` | Applications |
| ApplicationService_Create | `POST /api/v1/applications` | Applications → New application |
| ApplicationService_GetManifestsWithFiles | `POST /api/v1/applications/manifestsWithFiles` | Applications → More → Render local archive |
| ApplicationService_ServerSideDiff | `GET /api/v1/applications/{appName}/server-side-diff` | Applications → More → Server-side diff |
| ApplicationService_Update | `PUT /api/v1/applications/{application.metadata.name}` | Applications → More → Edit application |
| ApplicationService_ManagedResources | `GET /api/v1/applications/{applicationName}/managed-resources` | Applications → Diff → Managed resources |
| ApplicationService_ResourceTree | `GET /api/v1/applications/{applicationName}/resource-tree` | Applications → Overview → Resource tree |
| ApplicationService_Get | `GET /api/v1/applications/{name}` | Applications → Application details |
| ApplicationService_Delete | `DELETE /api/v1/applications/{name}` | Applications → More → Delete application |
| ApplicationService_Patch | `PATCH /api/v1/applications/{name}` | Applications → More → Patch application |
| ApplicationService_ListResourceEvents | `GET /api/v1/applications/{name}/events` | Applications → More → Events |
| ApplicationService_ListLinks | `GET /api/v1/applications/{name}/links` | Applications → More → Application links |
| ApplicationService_PodLogs2 | `GET /api/v1/applications/{name}/logs` | Applications → Pods → Logs |
| ApplicationService_GetManifests | `GET /api/v1/applications/{name}/manifests` | Applications → More → Generated manifests |
| ApplicationService_TerminateOperation | `DELETE /api/v1/applications/{name}/operation` | Applications → More → Stop operation during a running operation |
| ApplicationService_PodLogs | `GET /api/v1/applications/{name}/pods/{podName}/logs` | Applications → Pods → Logs, automatic fallback on HTTP 404 |
| ApplicationService_GetResource | `GET /api/v1/applications/{name}/resource` | Applications → Resource → Manifest, fallback when managed state is unavailable |
| ApplicationService_PatchResource | `POST /api/v1/applications/{name}/resource` | Applications → Resource → Tools → Patch resource |
| ApplicationService_DeleteResource | `DELETE /api/v1/applications/{name}/resource` | Applications → Resource tree → Resource → Delete Resource |
| ApplicationService_ListResourceActions | `GET /api/v1/applications/{name}/resource/actions` | Applications → Resource → Tools → Resource actions |
| ApplicationService_RunResourceAction | `POST /api/v1/applications/{name}/resource/actions` | Applications → Resource → Tools → Run action (legacy) |
| ApplicationService_RunResourceActionV2 | `POST /api/v1/applications/{name}/resource/actions/v2` | Applications → Resource → Tools → Run action |
| ApplicationService_ListResourceLinks | `GET /api/v1/applications/{name}/resource/links` | Applications → Resource → Tools → Resource links |
| ApplicationService_RevisionChartDetails | `GET /api/v1/applications/{name}/revisions/{revision}/chartdetails` | Applications → More → Chart details |
| ApplicationService_RevisionMetadata | `GET /api/v1/applications/{name}/revisions/{revision}/metadata` | Applications → More → Commit details |
| ApplicationService_GetOCIMetadata | `GET /api/v1/applications/{name}/revisions/{revision}/ocimetadata` | Applications → More → OCI metadata |
| ApplicationService_Rollback | `POST /api/v1/applications/{name}/rollback` | Applications → History → Roll back |
| ApplicationService_UpdateSpec | `PUT /api/v1/applications/{name}/spec` | Applications → More → Edit specification |
| ApplicationService_Sync | `POST /api/v1/applications/{name}/sync` | Applications → Sync |
| ApplicationService_GetApplicationSyncWindows | `GET /api/v1/applications/{name}/syncwindows` | Applications → More → Sync windows |
| ApplicationSetService_List | `GET /api/v1/applicationsets` | Explore → Application sets |
| ApplicationSetService_Create | `POST /api/v1/applicationsets` | Explore → Application sets → New application set |
| ApplicationSetService_Generate | `POST /api/v1/applicationsets/generate` | Explore → Application sets → Preview generated applications |
| ApplicationSetService_Get | `GET /api/v1/applicationsets/{name}` | Explore → Application sets → Application set details |
| ApplicationSetService_Delete | `DELETE /api/v1/applicationsets/{name}` | Explore → Application sets → Delete application set |
| ApplicationSetService_ListResourceEvents | `GET /api/v1/applicationsets/{name}/events` | Explore → Application sets → Events |
| ApplicationSetService_ResourceTree | `GET /api/v1/applicationsets/{name}/resource-tree` | Explore → Application sets → Resource tree |
| CertificateService_ListCertificates | `GET /api/v1/certificates` | Explore → Certificates |
| CertificateService_CreateCertificate | `POST /api/v1/certificates` | Explore → Certificates → Add certificates |
| CertificateService_DeleteCertificate | `DELETE /api/v1/certificates` | Explore → Certificates → Remove certificate |
| ClusterService_List | `GET /api/v1/clusters` | Explore → Clusters |
| ClusterService_Create | `POST /api/v1/clusters` | Explore → Clusters → Connect cluster |
| ClusterService_Get | `GET /api/v1/clusters/{id.value}` | Explore → Clusters → Cluster details |
| ClusterService_Update | `PUT /api/v1/clusters/{id.value}` | Explore → Clusters → Edit cluster |
| ClusterService_Delete | `DELETE /api/v1/clusters/{id.value}` | Explore → Clusters → Disconnect cluster |
| ClusterService_InvalidateCache | `POST /api/v1/clusters/{id.value}/invalidate-cache` | Explore → Clusters → Refresh cluster cache |
| ClusterService_RotateAuth | `POST /api/v1/clusters/{id.value}/rotate-auth` | Explore → Clusters → Rotate cluster token |
| GPGKeyService_List | `GET /api/v1/gpgkeys` | Explore → GPG keys |
| GPGKeyService_Create | `POST /api/v1/gpgkeys` | Explore → GPG keys → Import GPG key |
| GPGKeyService_Delete | `DELETE /api/v1/gpgkeys` | Explore → GPG keys → Remove GPG key |
| GPGKeyService_Get | `GET /api/v1/gpgkeys/{keyID}` | Explore → GPG keys → GPG key details |
| NotificationService_ListServices | `GET /api/v1/notifications/services` | Explore → Notification services |
| NotificationService_ListTemplates | `GET /api/v1/notifications/templates` | Explore → Notification templates |
| NotificationService_ListTriggers | `GET /api/v1/notifications/triggers` | Explore → Notification triggers |
| ProjectService_List | `GET /api/v1/projects` | Projects |
| ProjectService_Create | `POST /api/v1/projects` | Projects → New project |
| ProjectService_Get | `GET /api/v1/projects/{name}` | Projects → Project details |
| ProjectService_Delete | `DELETE /api/v1/projects/{name}` | Projects → More → Delete project |
| ProjectService_GetDetailedProject | `GET /api/v1/projects/{name}/detailed` | Projects → More → Effective project settings |
| ProjectService_ListEvents | `GET /api/v1/projects/{name}/events` | Projects → More → Events |
| ProjectService_GetGlobalProjects | `GET /api/v1/projects/{name}/globalprojects` | Projects → More → Inherited projects |
| ProjectService_ListLinks | `GET /api/v1/projects/{name}/links` | Projects → More → Project links |
| ProjectService_GetSyncWindowsState | `GET /api/v1/projects/{name}/syncwindows` | Projects → More → Sync windows |
| ProjectService_Update | `PUT /api/v1/projects/{project.metadata.name}` | Projects → More → Edit project |
| ProjectService_CreateToken | `POST /api/v1/projects/{project}/roles/{role}/token` | Projects → More → Create role token |
| ProjectService_DeleteToken | `DELETE /api/v1/projects/{project}/roles/{role}/token/{iat}` | Projects → More → Revoke role token |
| RepoCredsService_ListRepositoryCredentials | `GET /api/v1/repocreds` | Explore → Credential templates |
| RepoCredsService_CreateRepositoryCredentials | `POST /api/v1/repocreds` | Explore → Credential templates → Add credential template |
| RepoCredsService_UpdateRepositoryCredentials | `PUT /api/v1/repocreds/{creds.url}` | Explore → Credential templates → Edit credential template |
| RepoCredsService_DeleteRepositoryCredentials | `DELETE /api/v1/repocreds/{url}` | Explore → Credential templates → Remove credential template |
| RepositoryService_ListRepositories | `GET /api/v1/repositories` | Explore → Repositories |
| RepositoryService_CreateRepository | `POST /api/v1/repositories` | Explore → Repositories → Connect repository |
| RepositoryService_UpdateRepository | `PUT /api/v1/repositories/{repo.repo}` | Explore → Repositories → Edit repository |
| RepositoryService_Get | `GET /api/v1/repositories/{repo}` | Explore → Repositories → Repository details |
| RepositoryService_DeleteRepository | `DELETE /api/v1/repositories/{repo}` | Explore → Repositories → Disconnect repository |
| RepositoryService_ListApps | `GET /api/v1/repositories/{repo}/apps` | Explore → Repositories → Discover applications |
| RepositoryService_GetHelmCharts | `GET /api/v1/repositories/{repo}/helmcharts` | Explore → Repositories → Helm charts |
| RepositoryService_ListOCITags | `GET /api/v1/repositories/{repo}/oci-tags` | Explore → Repositories → OCI tags |
| RepositoryService_ListRefs | `GET /api/v1/repositories/{repo}/refs` | Explore → Repositories → Branches and tags |
| RepositoryService_ValidateAccess | `POST /api/v1/repositories/{repo}/validate` | Explore → Repositories → Test repository access |
| RepositoryService_GetAppDetails | `POST /api/v1/repositories/{source.repoURL}/appdetails` | Explore → Repositories → Source details |
| SessionService_Create | `POST /api/v1/session` | Sign in |
| SessionService_Delete | `DELETE /api/v1/session` | Settings → Sign out |
| SessionService_GetUserInfo | `GET /api/v1/session/userinfo` | Explore → My account |
| SettingsService_Get | `GET /api/v1/settings` | Explore → Server settings |
| SettingsService_GetPlugins | `GET /api/v1/settings/plugins` | Explore → Plugins |
| ApplicationService_Watch | `GET /api/v1/stream/applications` | Explore → Watch applications |
| ApplicationService_WatchResourceTree | `GET /api/v1/stream/applications/{applicationName}/resource-tree` | Applications → More → Watch resource tree |
| ApplicationSetService_Watch | `GET /api/v1/stream/applicationsets` | Explore → Application sets → Watch application sets |
| RepoCredsService_ListWriteRepositoryCredentials | `GET /api/v1/write-repocreds` | Explore → Write credentials |
| RepoCredsService_CreateWriteRepositoryCredentials | `POST /api/v1/write-repocreds` | Explore → Write credentials → Add write credentials |
| RepoCredsService_UpdateWriteRepositoryCredentials | `PUT /api/v1/write-repocreds/{creds.url}` | Explore → Write credentials → Edit write credentials |
| RepoCredsService_DeleteWriteRepositoryCredentials | `DELETE /api/v1/write-repocreds/{url}` | Explore → Write credentials → Remove write credentials |
| RepositoryService_ListWriteRepositories | `GET /api/v1/write-repositories` | Explore → Write repositories |
| RepositoryService_CreateWriteRepository | `POST /api/v1/write-repositories` | Explore → Write repositories → Connect write repository |
| RepositoryService_UpdateWriteRepository | `PUT /api/v1/write-repositories/{repo.repo}` | Explore → Write repositories → Edit write repository |
| RepositoryService_GetWrite | `GET /api/v1/write-repositories/{repo}` | Explore → Write repositories → Write repository details |
| RepositoryService_DeleteWriteRepository | `DELETE /api/v1/write-repositories/{repo}` | Explore → Write repositories → Disconnect write repository |
| RepositoryService_ValidateWriteAccess | `POST /api/v1/write-repositories/{repo}/validate` | Explore → Write repositories → Test write access |
| VersionService_Version | `GET /api/version` | Explore → Server version |
