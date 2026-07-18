# Interactive TUI and Clean Architecture Design

## Goal

Redesign `ready-to-ship-flutter-app doctor` as a friendly, keyboard-interactive terminal dashboard with a yellow visual identity, while refactoring the codebase into enforceable Clean Architecture modules that are easy for open-source contributors to understand and extend.

## User Experience

`doctor` enters an interactive alternate-screen dashboard when stdin and stdout are TTYs. It restores the terminal on exit and prints a compact final summary into shell history. Redirected output, `--no-tui`, `NO_COLOR`, `TERM=dumb`, and `--format json` remain deterministic and non-interactive.

The dashboard uses a single-column responsive layout inspired by Claude Code's conversational hierarchy:

- Yellow accent for branding, focus, selection, progress, shortcuts, and score meter
- Red blockers, green passes, yellow warnings/manual evidence, and dim skipped checks
- Compact plugin progress followed by a searchable and filterable findings list
- Expanded findings show evidence, metadata, duration, plugin source, and remediation
- Compact layout for small terminals and plain-glyph/no-color fallbacks

Keyboard controls:

- Up/Down or `j`/`k`: move selection
- Enter/Space: expand or collapse the selected finding
- `f`: cycle status filters
- `/`: search check IDs and summaries
- `y`: copy remediation and evidence
- `r`: rerun the complete doctor plan
- `?`: toggle help
- `q` or Escape: quit; while running, request cancellation confirmation
- Ctrl-C: cancel, restore terminal state, and exit 130

V1 is read-only. It does not edit attestations, change project files, or apply fixes.

## Architecture

Add a publishable `ready_to_ship_core` package between the protocol SDK and CLI:

```text
ready_to_ship_plugin_sdk
        ↑
ready_to_ship_core
  domain/       findings, filters, sessions, run events
  application/  use cases and ports
        ↑
ready_to_ship_flutter_app
  infrastructure/ files, processes, Pub, clipboard, terminal capabilities
  presentation/   TUI, plain text, JSON, themes, keymaps
  composition/    commands, dependency wiring, bundled plugin registry
        ↓
official plugin packages
```

`ready_to_ship_core` has no `dart:io`, `args`, ANSI, `dart_tui`, HTTP, or filesystem dependencies. Domain and application code are pure and independently testable. Infrastructure implements application ports. Presentation consumes application events and emits user intents; it does not start processes or write files directly.

The current CLI is split into focused command handlers and a composition root. `DoctorService` becomes an application use case that emits a sealed event stream: run started, plugin started, plugin completed, plugin failed, and report completed. The same event stream drives the live TUI, streaming plain output, and buffered JSON.

The TUI uses `dart_tui` 1.x behind an internal `TerminalApp` abstraction. A pure model-update-view implementation owns `DoctorTuiState`, key intents, selection, expansion, filters, search, viewport, run phase, and report state. Framework types remain inside the presentation adapter. Cancellation tokens propagate to process adapters so active plugin processes can be terminated cleanly.

## CLI Compatibility

Public doctor options:

```text
ready-to-ship-flutter-app doctor
  --tui / --no-tui
  --format text|json
  --color auto|always|never
  --offline
```

Automatic mode chooses TUI only for interactive input/output and a capable terminal. `--tui` returns an execution error when raw input is unavailable. `NO_COLOR` disables automatic styling unless `--color always` is explicitly selected.

JSON schema, scoring, plugin protocol, configuration, lock behavior, and exit codes 0/1/2 remain compatible. Confirmed cancellation uses exit 130. After report completion, quitting returns the report's normal exit code.

## Error Handling and Safety

- Terminal setup and teardown always run inside `try/finally`.
- Normal exit, exceptions, Ctrl-C, terminal resize, plugin failure, and clipboard failure restore raw mode, cursor, and alternate screen.
- Plugin failures remain diagnostics rather than app check failures.
- Clipboard failure shows a non-fatal message and never shells out implicitly.
- Rerun cancels no completed state accidentally; it creates a fresh session while retaining the current filter and query.
- Non-TTY and JSON modes never emit cursor movement or alternate-screen control sequences.

## Testing

- Domain tests: filters, selection bounds, expansion, rerun reset, score state, and event ordering
- Application tests: progress streaming, concurrency, cancellation, timeouts, and diagnostic separation
- Reducer/keymap tests: arrows, `j/k`, Enter, filter, search, copy, rerun, help, quit, resize, and Ctrl-C
- Golden frames at 40, 80, and 120 columns for running, ready, blocked, empty, error, color, and no-color states
- Adapter compatibility tests: unchanged JSON and ANSI-free piped text
- Process tests: child termination and terminal restoration on normal and exceptional exits
- Linux, macOS, and Windows CI plus pub dry runs for the new core package and changed CLI

## Contributor Experience

Add architecture documentation, an ADR for choosing `dart_tui`, `CONTRIBUTING.md`, issue and pull-request templates, module-boundary tests, and documented commands for formatting, analysis, tests, golden updates, and local TUI demos. Keep modules small, interfaces explicit, and framework dependencies at the repository edges.

## Acceptance Criteria

- Running `ready-to-ship-flutter-app doctor` in a supported interactive terminal opens the yellow keyboard-driven dashboard.
- Findings can be navigated, expanded, filtered, searched, copied, and rerun without editing the project.
- Piped text and JSON remain stable and CI-safe.
- Terminal state is restored after every exit path.
- Domain/application packages remain independent of I/O and TUI frameworks.
- All existing tests remain green and the new architecture, interaction, golden, cancellation, and compatibility suites pass across supported operating systems.
