# Argo CD Flutter

Android and web are the CI targets. Use the default branch. Run commands in the pinned Nix environment with `devenv shell`, then `flutter pub get`, `flutter analyze`, `flutter test` and `flutter build web --release`. Android builds also require an Android SDK.

## Structure

- `lib/main.dart` wires services. `AppController` owns authentication, serialized writes, and separate application and project state. Load other data on demand.
- `lib/core/api/operation.dart` defines REST routes. Keep [API.md](API.md) in sync. Use raw path arguments with `ApiCall` and qualified application names with `appCall`. The destination namespace is separate from the Application namespace.
- `NetworkArgoCdApi` handles auth, response checks, streams and domain decoding. Keep credentials out of query parameters, diagnostics and screenshots. The saved sign-in URL must never change a stored session’s server.
- `lib/features/explore` binds contextual operations to menus, input forms and result screens. Confirm writes, include the target, and avoid repeating a successful write after a failed refresh.
- For diffs, honor Argo CD’s `modified` flag and compare predicted and normalized live states. Raw manifests include server defaults.

## Design and tests

Use Material 3, Inter for UI, Inter Display for headings and JetBrains Mono for code. Use the theme and primitives in `lib/ui`. Pair status colors with text and use `AppColors.statusForeground` for contrast. The shell switches to sidebar navigation at 900 logical pixels.

Use the fakes in `test/test_helpers.dart`. Test HTTP behavior via the injectable adapter. Use `appClock()` for relative time. Regenerate intentional visual changes with `flutter test --update-goldens test/goldens`, inspect the PNGs, then rerun the suite without updating.
