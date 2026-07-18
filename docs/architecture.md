# Architecture

The workspace follows Clean Architecture: policy and state point inward; I/O and frameworks point outward.

```mermaid
flowchart LR
  CLI["CLI composition and commands"] --> APP["Application doctor event stream"]
  TUI["dart_tui adapter"] --> APP
  TUI --> DOMAIN["Core immutable session and scoring"]
  APP --> DOMAIN
  PROCESS["Process and filesystem adapters"] --> APP
  PLUGINS["Official and third-party plugins"] --> SDK["Versioned plugin SDK"]
  APP --> SDK
  DOMAIN --> SDK
```

## Dependency rules

- `ready_to_ship_core` owns score calculation, doctor events, filters, selection, expansion, and application ports. It may not import `dart:io`, `args`, `dart_tui`, HTTP, filesystem, or plugin implementations.
- `ready_to_ship_plugin_sdk` owns the semantic-versioned wire protocol and plugin runner.
- `application/` orchestrates use cases through ports and emits deterministic events.
- `commands/` translates parsed CLI requests into application calls.
- `composition/` resolves bundled dependencies and executable wiring.
- `infrastructure/` owns process cancellation and terminal resource guards.
- `presentation/` owns text, JSON, and TUI rendering. Only `presentation/tui/dart_tui_app.dart` imports `dart_tui`; its reducer and frame renderer remain deterministic and unit-testable.
- Official plugins depend on the SDK, never on CLI presentation.

Interactive TTYs select the TUI, non-TTY output selects plain text, and `--format json` always selects JSON. Scoring and verdicts are calculated before presentation and cannot be changed by UI code.

## Adding a finding or plugin

Prefer a plugin check when evidence can be collected independently. Define the check in its manifest, return protocol `CheckResult` values, add contract tests, and document platform limitations. Use manual evidence only when no deterministic local or official API check exists. Optional vendor choices belong in optional plugins, not the universal release baseline.

## Testing layers

- Core reducer and scoring tests prove policy without I/O.
- TUI reducer/view tests prove keyboard and responsive frames without a terminal.
- Adapter tests prove framework messages, clipboard commands, cancellation, and restoration.
- Plugin contract tests cover malformed, incompatible, timed-out, and crashing executables.
- CLI integration tests protect JSON/text compatibility and bundled executable resolution.
