# ADR 0001: Use dart_tui behind an internal adapter

- Status: accepted
- Date: 2026-07-18

## Context

The doctor needs a friendly keyboard UI with live progress, resizing, clipboard support, alternate-screen restoration, and cross-platform input decoding. Reimplementing those terminal primitives would add risk, especially around Ctrl-C and Windows behavior.

## Decision

Use `dart_tui` 1.x for the runtime loop and terminal lifecycle. Confine framework types to `presentation/tui/dart_tui_app.dart`. Keep doctor state, actions, key intent mapping, theme decisions, and frame generation in framework-independent Dart files.

## Consequences

Contributors can test nearly all UI behavior without a PTY. Plain text and JSON remain independent fallbacks. Replacing the framework requires a new adapter rather than changes to scoring or application orchestration. Upgrades require adapter and PTY smoke tests because the dependency controls raw mode, cursor visibility, signals, clipboard escape sequences, and alternate-screen restoration.
