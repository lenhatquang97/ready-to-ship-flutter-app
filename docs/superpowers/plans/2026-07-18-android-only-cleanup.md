# Android-Only Cleanup Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Remove the manual-release and iOS-release packages and make every active product path Android-only.

**Architecture:** Keep the existing CLI and plugin protocol, but narrow project configuration and every bundled plugin manifest to Android. Remove deleted packages from composition and dependency resolution, then replace iOS-only test data and documentation with Android or platform-neutral examples.

**Tech Stack:** Dart 3.11, Flutter 3.44 fixtures, Dart workspace packages, `package:test`, GitHub Actions.

## Global Constraints

- Delete `plugins/ready_to_ship_ios_release` and `plugins/ready_to_ship_manual_release` completely.
- Android is the only accepted and default product platform.
- Historical files under `docs/superpowers/` and existing `.superpowers/` artifacts remain unchanged.
- Preserve unrelated worktree edits, especially `packages/ready_to_ship_flutter_app/test/tui/terminal_process_exit_test.dart`.
- Do not add an iOS compatibility or deprecation layer.

---

### Task 1: Narrow configuration and CLI composition

**Files:**
- Modify: `packages/ready_to_ship_flutter_app/test/config_test.dart`
- Modify: `packages/ready_to_ship_flutter_app/lib/src/config.dart`
- Modify: `packages/ready_to_ship_flutter_app/lib/src/cli.dart`
- Modify: `packages/ready_to_ship_flutter_app/test/integration_cli_test.dart`

**Interfaces:**
- Consumes: existing `ProjectConfig.fromYaml`, `ProjectConfig.platforms`, and bundled plugin dispatch.
- Produces: `ProjectConfig` with default `{'android'}` and bundled plugin IDs `flutter_core` and `android_release`.

- [ ] **Step 1: Write failing Android-only configuration tests**

Change the minimal-config test to omit `platforms`, assert `{'android'}`, and add:

```dart
test('rejects unsupported platforms', () {
  expect(
    () => ProjectConfig.fromYaml('platforms: [ios]\nplugins: []'),
    throwsA(isA<FormatException>()),
  );
});
```

- [ ] **Step 2: Run the configuration test and verify red**

Run: `dart test packages/ready_to_ship_flutter_app/test/config_test.dart`

Expected: failure because the default still includes iOS and iOS is still accepted.

- [ ] **Step 3: Implement Android-only configuration and composition**

Use `const {'android'}` as the constructor default, validate with `const {'android'}.contains`, default deserialization to `const ['android']`, remove both deleted-package imports, and reduce `_officialPluginIds` and `_runBundledPlugin` to the Flutter-core and Android-release plugins. Update the integration fixture to create only Android files, configure only those two plugin IDs, and remove manual attestations.

- [ ] **Step 4: Verify configuration and integration tests green**

Run: `dart test packages/ready_to_ship_flutter_app/test/config_test.dart packages/ready_to_ship_flutter_app/test/integration_cli_test.dart`

Expected: both test files pass.

### Task 2: Narrow shared plugins to Android

**Files:**
- Modify: `plugins/ready_to_ship_flutter_core/test/flutter_core_plugin_test.dart`
- Modify: `plugins/ready_to_ship_flutter_core/lib/ready_to_ship_flutter_core.dart`
- Modify: `plugins/ready_to_ship_playbook/test/playbook_plugin_test.dart`
- Modify: `plugins/ready_to_ship_playbook/lib/ready_to_ship_playbook.dart`
- Modify: `plugins/ready_to_ship_policy_intelligence/lib/ready_to_ship_policy_intelligence.dart`

**Interfaces:**
- Consumes: `ReadyToShipPlugin`, `PluginManifest`, and `CheckRequest.platforms`.
- Produces: manifests with `supportedPlatforms: {'android'}` and no iOS checks or artifacts.

- [ ] **Step 1: Add failing manifest/build assertions**

In the Flutter-core test, assert:

```dart
expect(plugin.manifest.supportedPlatforms, {'android'});
expect(plugin.manifest.checks.map((check) => check.id),
    isNot(contains('flutter.ios_build')));
expect(results.map((result) => result.checkId),
    isNot(contains('flutter.ios_build')));
```

In the playbook test, remove creation of `GoogleService-Info.plist`, request only `{'android'}`, and assert `PlaybookPlugin().manifest.supportedPlatforms == {'android'}`.

- [ ] **Step 2: Run targeted plugin tests and verify red**

Run: `dart test plugins/ready_to_ship_flutter_core/test plugins/ready_to_ship_playbook/test`

Expected: manifest and iOS-build assertions fail against current behavior.

- [ ] **Step 3: Implement Android-only plugin behavior**

Remove the `flutter.ios_build` definition and invocation, simplify `_buildResult` to run `flutter build appbundle`, remove the iOS Firebase file branch, set all three manifests to `{'android'}`, and change the policy-analysis instruction to `Android release-policy changes`.

- [ ] **Step 4: Verify targeted plugin tests green**

Run: `dart test plugins/ready_to_ship_flutter_core/test plugins/ready_to_ship_playbook/test plugins/ready_to_ship_policy_intelligence/test`

Expected: all targeted plugin tests pass.

### Task 3: Remove packages and dependency/CI references

**Files:**
- Delete: `plugins/ready_to_ship_ios_release/`
- Delete: `plugins/ready_to_ship_manual_release/`
- Modify: `pubspec.yaml`
- Modify: `packages/ready_to_ship_flutter_app/pubspec.yaml`
- Modify: `.github/workflows/ci.yml`
- Regenerate: `pubspec.lock` if dependency resolution changes it.

**Interfaces:**
- Consumes: Dart workspace membership and application dependencies.
- Produces: a resolvable workspace containing no deleted package.

- [ ] **Step 1: Delete the two package trees and their explicit references**

Remove both directories, workspace entries, application dependencies, and CI test paths.

- [ ] **Step 2: Resolve dependencies**

Run: `dart pub get`

Expected: exit 0 and no lockfile entries for either deleted package.

- [ ] **Step 3: Compile-check the CLI composition**

Run: `dart analyze packages/ready_to_ship_flutter_app/lib plugins/ready_to_ship_flutter_core/lib plugins/ready_to_ship_playbook/lib plugins/ready_to_ship_policy_intelligence/lib`

Expected: no errors or warnings.

### Task 4: Convert platform-specific fixtures and public documentation

**Files:**
- Modify: active tests returned by `rg -l -i '\bios\b|ios_|xcode' packages plugins --glob '*.dart'` excluding deleted packages.
- Modify: `packages/ready_to_ship_flutter_app/test/tui/goldens/framed_brief_not_ready_80.txt`
- Modify: `packages/ready_to_ship_flutter_app/test/tui/goldens/framed_brief_running_80.txt`
- Modify: `README.md`
- Modify: `docs/configuration.md`
- Modify: `docs/ci.md`
- Modify: `docs/plugin-authoring.md`
- Modify: `packages/ready_to_ship_flutter_app/pubspec.yaml`
- Modify: `packages/ready_to_ship_flutter_app/CHANGELOG.md`

**Interfaces:**
- Consumes: test fixtures whose platform names are incidental to generic behavior.
- Produces: Android or platform-neutral fixtures and Android-only current documentation.

- [ ] **Step 1: Replace incidental iOS fixtures**

Use Android check/plugin identifiers in generic session, lifecycle, doctor-service, protocol, TUI event/view/reducer tests and matching goldens. Preserve each test's original behavioral assertion; change only the platform-specific sample data.

- [ ] **Step 2: Update public copy and examples**

Describe an Android production-readiness doctor, show only Android scoring/check packs, use `platforms: [android]`, show plugin manifests with `{'android'}`, and remove iOS CI-host guidance and manual-attestation claims.

- [ ] **Step 3: Format and run affected tests**

Run: `dart format packages plugins`

Run: `dart test packages/ready_to_ship_core/test packages/ready_to_ship_plugin_sdk/test packages/ready_to_ship_flutter_app/test plugins/ready_to_ship_flutter_core/test plugins/ready_to_ship_android_release/test plugins/ready_to_ship_policy_intelligence/test plugins/ready_to_ship_playbook/test`

Expected: all tests pass.

### Task 5: Verify the complete Android-only repository

**Files:**
- Inspect: all active source, configuration, workflow, and public documentation.

**Interfaces:**
- Consumes: completed cleanup.
- Produces: evidence that product-level iOS support and deleted package references are absent.

- [ ] **Step 1: Verify formatting and static analysis**

Run: `dart format --output=none --set-exit-if-changed .`

Run: `dart analyze`

Expected: both commands exit 0.

- [ ] **Step 2: Run the full workspace test command**

Run: `dart test packages/ready_to_ship_core/test packages/ready_to_ship_plugin_sdk/test packages/ready_to_ship_flutter_app/test plugins/ready_to_ship_flutter_core/test plugins/ready_to_ship_android_release/test plugins/ready_to_ship_policy_intelligence/test plugins/ready_to_ship_playbook/test`

Expected: all tests pass.

- [ ] **Step 3: Compile the CLI**

Run: `dart compile exe packages/ready_to_ship_flutter_app/bin/ready_to_ship_flutter_app.dart -o build/ready-to-ship-flutter-app`

Expected: executable generation succeeds.

- [ ] **Step 4: Search for stale active references**

Run:

```bash
rg -uuu -n -i 'ready_to_ship_ios_release|ready_to_ship_manual_release|\bios\b|ios_|xcode|iphone|cocoapods|podspec' . \
  --glob '!build/**' --glob '!**/.dart_tool/**' --glob '!**/.git/**' \
  --glob '!docs/superpowers/**' --glob '!.superpowers/**'
```

Expected: no matches.

- [ ] **Step 5: Review the diff and worktree ownership**

Run: `git status --short && git diff --check && git diff --stat`

Expected: cleanup changes are present, whitespace checks pass, and the pre-existing `terminal_process_exit_test.dart` modification remains preserved.
