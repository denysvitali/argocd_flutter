# ArgoCD Flutter

<p align="left">
  <img src="assets/branding/app_icon.svg" width="96" alt="ArgoCD Flutter app icon" />
</p>

A Flutter client for Argo CD on Android and the web. See the [operation map](API.md) for all 106 REST operations in the Argo CD 3.6.7 contract, including compatibility fallbacks.

- **Dashboard** shows health, drift, incidents and recent syncs. Tap a count to inspect the matching applications.
- **Apps** supports search, filters, Git application creation, sync and rollback. Open **More** for events, sync windows, revisions, manifests, editing and deletion. The lightning button on a resource manifest opens actions, events, links and patching.
- **Projects** connects applications with source and destination rules, global projects, windows and role tokens.
- **Explore** opens application sets, clusters, repositories, credentials, accounts, trust, notifications, watches and server information. Select an item to see its actions.
- **Settings** manages appearance, monitoring and the saved address for the next login.

Existing installs need to sign in once after upgrading. The app now stores the session and its server together in secure storage. Web deployments need a secure context and a server that allows requests from the web origin. Argo CD enforces access permissions.

## Screenshots

<img src="test/goldens/goldens/fleet_dashboard_light.png" width="220" alt="Dashboard light" />
<img src="test/goldens/goldens/fleet_applications_dark.png" width="220" alt="Applications dark" />
<img src="test/goldens/goldens/explore_light.png" width="220" alt="Explore light" />

## Setup

1. Install `devenv`: `curl -fsSL https://devenv.sh | bash`
2. Enter the shell: `devenv shell`
3. Fetch packages: `devenv shell -- flutter pub get`
4. Run locally: `devenv shell -- flutter run`

## SSO sign-in

On Android, enter the HTTPS Argo CD server URL and choose **Sign in with SSO**.
The app opens the system browser and uses the same OIDC client and loopback
callback as the Argo CD CLI. For a direct OIDC provider, its CLI client must
allow `http://localhost:8085/auth/callback`; configure `cliClientID` in Argo CD
when the CLI uses a separate client. The provider must support authorization
code with PKCE. Browser sign-in requires network access to both Argo CD and the
identity provider. SSO is currently available on Android; web and other
platforms can still sign in with local Argo CD credentials.

## Quality Checks

- Analyze: `devenv shell -- flutter analyze`
- Test: `devenv shell -- flutter test`
- Build Android debug APK: `devenv shell -- flutter build apk --debug`
- Build web bundle: `devenv shell -- flutter build web --release`

## CI

The repository includes:

- `devenv.nix` aligned with `../happy_flutter`
- GitHub Actions for analysis, tests, APK builds, and web builds
