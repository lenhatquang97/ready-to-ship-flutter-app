# Android-Only Cleanup Design

## Goal

Convert `ready-to-ship-flutter-app` from an Android-and-iOS readiness doctor into an Android-only project. Remove the manual-release and iOS-release plugins, eliminate remaining iOS behavior and documentation, and preserve unrelated work already present in the repository.

## Scope

The cleanup will:

- delete `plugins/ready_to_ship_ios_release`;
- delete `plugins/ready_to_ship_manual_release`;
- remove both packages from workspace and application dependencies;
- remove their imports and registrations from the CLI;
- make Android the sole accepted and default platform;
- remove iOS build checks from the shared Flutter plugin;
- remove iOS-specific checks and wording from playbook and policy-intelligence plugins;
- update public documentation, examples, package descriptions, and changelogs to describe Android-only behavior;
- delete tests owned by removed plugins and convert remaining iOS-specific fixtures to Android or platform-neutral fixtures where the tested behavior is not platform-specific; and
- regenerate dependency metadata affected by package removal.

Historical implementation plans and design documents will remain unchanged because they record past work rather than current product behavior. Incidental words such as `Platform.isMacOS` may remain only when they are required for host compatibility and do not implement iOS product support.

## Architecture and Data Flow

The CLI will construct an Android-only plugin set. Configuration parsing will default to `android` and reject any platform other than `android`. The shared Flutter checks will run analysis, tests, and Android build feasibility only. Playbook and policy checks will inspect Android project artifacts and Android release-policy changes only.

No deleted plugin will remain in workspace membership, package dependencies, imports, executable registration, lockfile resolution, or current user-facing documentation.

## Error Handling

Existing configuration error behavior will remain, with validation narrowed to the Android platform. Android host/tooling failures will continue to be reported through the current check-result and diagnostic mechanisms. No compatibility alias or deprecation path will be added for iOS configuration because the purpose of this cleanup is to simplify the concept before release.

## Testing and Verification

Tests will verify that:

- default configuration selects only Android;
- explicit Android configuration remains valid;
- iOS configuration is rejected;
- CLI and integration flows operate without the deleted packages;
- remaining plugins expose Android-only platform support and behavior; and
- documentation and active source contain no product-level iOS references.

Verification will include dependency resolution, Dart formatting checks, static analysis, the full test suite, and a repository search for active iOS and deleted-package references. Existing unrelated modifications in the TUI files and `.superpowers` directory will not be overwritten or included in cleanup-specific edits.
