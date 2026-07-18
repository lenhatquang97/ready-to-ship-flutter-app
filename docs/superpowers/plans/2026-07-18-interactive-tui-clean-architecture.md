# Interactive TUI and Clean Architecture Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Make `ready-to-ship-flutter-app doctor` open a yellow, keyboard-interactive findings dashboard in capable terminals while preserving deterministic plain-text/JSON modes and enforcing Clean Architecture boundaries.

**Architecture:** Add a pure `ready_to_ship_core` package for doctor domain state, run events, filtering, selection, and application ports. Keep filesystem/process adapters and command composition in the CLI package, and isolate `dart_tui` behind a presentation adapter driven by a pure model-update-view reducer.

**Tech Stack:** Dart 3.11, `dart_tui` 1.x, existing `args`/`test` packages, ANSI-free domain code, Dart workspace packages.

## Global Constraints

- Preserve plugin protocol 1.0.0, doctor report schema 1.0.0, score semantics, lock behavior, and exit codes 0/1/2.
- Confirmed user cancellation exits 130 and always restores raw mode, cursor, and alternate screen.
- TUI is read-only: it may navigate, expand, filter, search, copy, rerun, show help, and quit, but it may not edit project files or attestations.
- Yellow is the primary accent; semantic blocker/pass/skipped colors and `NO_COLOR`/plain-glyph fallbacks remain accessible.
- JSON never emits progress or ANSI; non-TTY text never emits cursor-control sequences.
- `ready_to_ship_core` must not import `dart:io`, `args`, `dart_tui`, HTTP, filesystem, or plugin implementation packages.

---

### Task 1: Pure Core Package and Architecture Boundary

**Files:**
- Create: `packages/ready_to_ship_core/pubspec.yaml`
- Create: `packages/ready_to_ship_core/lib/ready_to_ship_core.dart`
- Create: `packages/ready_to_ship_core/lib/src/domain/doctor_session.dart`
- Create: `packages/ready_to_ship_core/lib/src/domain/doctor_run_event.dart`
- Create: `packages/ready_to_ship_core/lib/src/application/doctor_run.dart`
- Move: `packages/ready_to_ship_flutter_app/lib/src/scoring.dart` into core
- Test: `packages/ready_to_ship_core/test/doctor_session_test.dart`
- Test: `packages/ready_to_ship_core/test/architecture_test.dart`

**Interfaces:**
- Produces `FindingFilter { all, blockers, warnings, manual }`, immutable `DoctorSession`, and `DoctorSession.reduce(DoctorSessionIntent)`.
- Produces sealed `DoctorRunEvent` variants: `DoctorRunStarted`, `PluginRunStarted`, `PluginRunCompleted`, `PluginRunFailed`, `DoctorRunCompleted`, and `DoctorRunCancelled`.
- Produces `abstract interface class DoctorRun { Stream<DoctorRunEvent> execute(DoctorRunRequest request); Future<void> cancel(); }`.
- Exports `calculateReport` from `ready_to_ship_core` without changing its public signature.

- [ ] Write failing tests proving selection clamps to visible findings, expansion toggles by check ID, filters/search compose, rerun resets run state but retains filter/query, and core source imports no forbidden libraries.
- [ ] Run `dart test packages/ready_to_ship_core/test`; expect failures because the package and types do not exist.
- [ ] Implement the package, immutable state reducer, event types, application port, and scoring move; update workspace and CLI dependencies.
- [ ] Run core tests and the existing scoring tests; expect all to pass.
- [ ] Commit with `feat: add pure doctor core package`.

### Task 2: Event-Driven Doctor Application and Cancellation

**Files:**
- Create: `packages/ready_to_ship_flutter_app/lib/src/application/run_doctor.dart`
- Create: `packages/ready_to_ship_flutter_app/lib/src/application/cancellation_token.dart`
- Create: `packages/ready_to_ship_flutter_app/lib/src/infrastructure/process_plugin_gateway.dart`
- Refactor: `packages/ready_to_ship_flutter_app/lib/src/doctor_service.dart`
- Refactor: `packages/ready_to_ship_flutter_app/lib/src/process_plugin_client.dart`
- Test: `packages/ready_to_ship_flutter_app/test/run_doctor_test.dart`
- Test: `packages/ready_to_ship_flutter_app/test/process_cancellation_test.dart`

**Interfaces:**
- `RunDoctor` implements `DoctorRun` and emits deterministic plugin lifecycle events before the final report.
- `CancellationToken` exposes `bool get isCancelled`, `Future<void> get whenCancelled`, and idempotent `cancel()`.
- `ProcessPluginGateway` tracks active `Process` handles and kills them when cancellation is requested.

- [ ] Write failing event-order tests with two fake plugins and a cancellation test using a long-running fixture process.
- [ ] Run the focused tests; expect missing event pipeline and cancellation APIs.
- [ ] Implement the event stream as the single orchestration path; retain concurrent plugin execution, diagnostics, redaction, timeout, and lock semantics.
- [ ] Run focused and existing doctor/process tests; expect all to pass.
- [ ] Commit with `refactor: stream doctor run events`.

### Task 3: CLI Composition and Adaptive Presentation Selection

**Files:**
- Create: `packages/ready_to_ship_flutter_app/lib/src/composition/cli_app.dart`
- Create: `packages/ready_to_ship_flutter_app/lib/src/composition/bundled_plugins.dart`
- Create: `packages/ready_to_ship_flutter_app/lib/src/commands/doctor_command.dart`
- Create: `packages/ready_to_ship_flutter_app/lib/src/presentation/presenter.dart`
- Move: plain/JSON rendering into `presentation/plain_doctor_presenter.dart` and `presentation/json_doctor_presenter.dart`
- Reduce: `packages/ready_to_ship_flutter_app/lib/src/cli.dart` to compatibility exports/delegation
- Test: `packages/ready_to_ship_flutter_app/test/presentation_selection_test.dart`
- Test: `packages/ready_to_ship_flutter_app/test/cli_test.dart`

**Interfaces:**
- Add `TerminalCapabilities(isInputTty, isOutputTty, term, noColor, supportsAnsi)`.
- Add `DoctorPresentationMode { tui, text, json }` and pure `selectPresentationMode(...)`.
- Add doctor options `--tui`, `--no-tui`, and `--color auto|always|never`; retain `--format text|json` and `--offline`.

- [ ] Write failing table-driven tests for TTY auto mode, piped text, JSON, `TERM=dumb`, `NO_COLOR`, forced TUI failure, and color precedence.
- [ ] Run focused CLI tests; expect missing capability and mode-selection types.
- [ ] Split commands/composition/presenters and implement option parsing without changing existing command outputs or exit codes.
- [ ] Run CLI, renderer, integration, and compatibility tests; expect all to pass.
- [ ] Commit with `refactor: separate CLI composition and presenters`.

### Task 4: Pure TUI State, Theme, Keymap, and Views

**Files:**
- Create: `packages/ready_to_ship_flutter_app/lib/src/presentation/tui/doctor_tui_state.dart`
- Create: `packages/ready_to_ship_flutter_app/lib/src/presentation/tui/doctor_tui_reducer.dart`
- Create: `packages/ready_to_ship_flutter_app/lib/src/presentation/tui/doctor_tui_theme.dart`
- Create: `packages/ready_to_ship_flutter_app/lib/src/presentation/tui/doctor_tui_view.dart`
- Create: `packages/ready_to_ship_flutter_app/lib/src/presentation/tui/doctor_keymap.dart`
- Test: `packages/ready_to_ship_flutter_app/test/tui/doctor_tui_reducer_test.dart`
- Test: `packages/ready_to_ship_flutter_app/test/tui/doctor_tui_golden_test.dart`

**Interfaces:**
- `DoctorTuiState` wraps core `DoctorSession` plus viewport width/height, help/cancel overlays, notice text, and active run phase.
- `DoctorTuiAction` includes move, toggle, cycle filter, begin/update/submit search, copy, rerun, resize, help, request/confirm cancellation, and quit.
- `renderDoctorFrame(state, theme)` returns a deterministic ANSI-aware string independent of stdin/stdout.

- [ ] Write failing reducer tests for every key action and golden expectations for 40/80/120 columns in running, ready, blocked, empty, error, and no-color states.
- [ ] Run TUI tests; expect missing state/reducer/view implementation.
- [ ] Implement responsive single-column frames, yellow focus/progress, semantic colors, glyph fallbacks, expansion details, footer shortcuts, overlays, clipping, and scrolling.
- [ ] Run reducer and golden tests; expect exact frames to pass.
- [ ] Commit with `feat: add doctor TUI model and views`.

### Task 5: dart_tui Runtime Adapter and Interactive Doctor

**Files:**
- Modify: `packages/ready_to_ship_flutter_app/pubspec.yaml`
- Create: `packages/ready_to_ship_flutter_app/lib/src/presentation/tui/dart_tui_app.dart`
- Create: `packages/ready_to_ship_flutter_app/lib/src/infrastructure/terminal_runtime.dart`
- Create: `packages/ready_to_ship_flutter_app/lib/src/infrastructure/clipboard_gateway.dart`
- Modify: `packages/ready_to_ship_flutter_app/lib/src/commands/doctor_command.dart`
- Test: `packages/ready_to_ship_flutter_app/test/tui/dart_tui_adapter_test.dart`
- Test: `packages/ready_to_ship_flutter_app/test/tui/terminal_restoration_test.dart`

**Interfaces:**
- `DartTuiDoctorApp.run(DoctorRun run, DoctorTuiState initialState)` returns the final process exit code.
- `TerminalRuntime.runGuarded` owns raw mode, alternate screen, cursor visibility, signal handling, and unconditional restoration.
- Clipboard uses `dart_tui` clipboard support and returns a non-fatal failure result.

- [ ] Add `dart_tui: ^1.0.0` and inspect its installed public APIs before writing adapter tests.
- [ ] Write failing adapter tests for key conversion, event-to-state updates, copy notices, rerun, quit/cancellation exit codes, resize, and restoration after injected exceptions.
- [ ] Implement the framework adapter with all `dart_tui` types confined to this directory and infrastructure boundary.
- [ ] Run TUI adapter tests, then launch a PTY smoke fixture and verify the first frame, arrow navigation, expansion, and clean exit.
- [ ] Commit with `feat: launch interactive doctor dashboard`.

### Task 6: Contributor Experience, Compatibility, and Release Verification

**Files:**
- Create: `CONTRIBUTING.md`
- Create: `docs/architecture.md`
- Create: `docs/adr/0001-use-dart-tui.md`
- Create: `.github/ISSUE_TEMPLATE/bug_report.yml`
- Create: `.github/ISSUE_TEMPLATE/feature_request.yml`
- Create: `.github/pull_request_template.md`
- Modify: `README.md`
- Modify: `.github/workflows/ci.yml`
- Modify: package READMEs/changelogs and JSON/text compatibility tests

**Interfaces:**
- Document local `dart run packages/ready_to_ship_flutter_app/bin/ready_to_ship_flutter_app.dart doctor` and installed `ready-to-ship-flutter-app doctor` workflows.
- Document TUI keymap, fallbacks, architecture dependency rule, test/golden commands, and contribution process.

- [ ] Write compatibility tests proving the JSON fixture is unchanged and piped text contains no alternate-screen/cursor ANSI sequences.
- [ ] Add contributor documentation, ADR, templates, architecture diagram, demo instructions, CI core-package tests, TUI golden tests, and pub dry runs.
- [ ] Run formatter verification, analyzer, all workspace tests, native compilation, native `init`/`doctor` smoke test, PTY TUI smoke test, and pub dry runs.
- [ ] Confirm terminal state is normal after success, cancellation, and injected failure paths.
- [ ] Commit with `docs: add TUI contributor workflow`.
