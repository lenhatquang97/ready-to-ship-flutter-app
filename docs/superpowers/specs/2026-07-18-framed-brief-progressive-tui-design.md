# Framed Brief Progressive TUI Design

## Status

Approved in conversation on 2026-07-18. This document refines the presentation layer described in [Interactive TUI and Clean Architecture Design](2026-07-18-interactive-tui-clean-architecture-design.md). The earlier document remains authoritative for CLI compatibility, package boundaries, terminal safety, and non-interactive behavior. Where the two documents differ on visual layout, this document takes precedence.

## Goal

Redesign the interactive `ready-to-ship-flutter-app doctor` dashboard as a clean, yellow, keyboard-driven "Framed Brief". It should establish a recognizable identity immediately, make the production verdict and score easy to scan, reveal findings progressively while checks run, and preserve the deterministic behavior required by CI and JSON consumers.

The visual hierarchy is inspired by the clarity of Claude Code's terminal interface, but uses original Ready to Ship naming, yellow branding, release-readiness content, and interaction patterns.

## Scope

This change covers the interactive doctor presentation, responsive layout, progressive rendering, navigation, details, and presentation tests. It does not change:

- check execution or plugin concurrency;
- scoring, thresholds, critical-failure rules, or exit codes;
- the plugin protocol or report schema;
- text output selected by `--no-tui` or a non-interactive terminal;
- JSON output selected by `--format json`;
- policy, attestation, or project configuration data.

## Chosen Direction

The approved direction is **A · Framed Brief** from the visual exploration. Its defining elements are:

1. A compact yellow bordered identity panel reading `✦ Ready to Ship · Flutter Doctor`.
2. A prominent production-readiness section containing verdict, score, target, and progress.
3. Restrained status counts instead of a dense metrics table.
4. A findings list optimized for summary scanning.
5. Inline expansion for evidence and remediation.
6. A persistent, low-contrast keyboard shortcut bar.

The UI must not reproduce Claude Code branding, its oversized wordmark, or its onboarding copy.

## Screen Structure

At a normal terminal size, the screen uses one content column:

```text
╭──────────────────────────────────────────────╮
│  ✦  Ready to Ship · Flutter Doctor          │
╰──────────────────────────────────────────────╯

Production readiness                         NOT READY
████████████████░░░░░░░░  65.2%   target 90%
13 passed   1 failed   3 warnings   7 manual

Findings  all   26 checks · / search · f filter

❯  ●  android.target_api
      Target API could not be resolved
      Kotlin DSL uses flutter.targetSdkVersion

   ▲  android.permissions
      Camera and microphone need disclosure evidence

   ✓  ios.privacy_descriptions
      3 user-facing descriptions found

────────────────────────────────────────────────
↑↓ move   enter inspect   / search   ? help   q quit
```

The renderer may substitute ASCII glyphs when Unicode is unavailable. Border width follows the content rather than spanning the entire terminal, with a maximum content width so very wide terminals remain readable.

## Progressive Run Behavior

The TUI opens immediately after terminal capability checks. It does not wait for the complete report.

- `DoctorRunStarted` resets run-specific state and shows an indeterminate progress treatment until the first results arrive.
- `PluginRunStarted` updates a muted activity line such as `Checking android_release…`.
- `PluginRunCompleted` appends results and refreshes visible findings, provisional counts, and progress.
- While running, the progress meter represents completed plugins rather than a readiness score. The final `READY` or `NOT READY` verdict is not presented as authoritative.
- `PluginRunFailed` appears as an execution diagnostic and is not styled as an application finding.
- `DoctorRunCompleted` replaces provisional data with the authoritative report, final score, category results, and verdict.
- `DoctorRunCancelled` retains completed findings, labels the run cancelled, and never implies a trustworthy verdict.

The UI may calculate display-only status counts from currently received results. It must never independently calculate the readiness score, criticality, or final verdict. With the current event contract, the score field displays `checking…` until the final report arrives. After completion, `DoctorReport.hasCriticalFailure` may add a `critical blocker` badge, but the TUI must not invent an exact critical-failure count.

## Findings and Status Language

Findings use shape and text as well as color:

| Status | Glyph | Color | Meaning |
| --- | --- | --- | --- |
| Fail | `●` | red | failed production check |
| Warning | `▲` | yellow | partial readiness or review required |
| Manual | `◆` | yellow | evidence still needs human confirmation |
| Pass | `✓` | green | check passed |
| Skipped | `–` | muted | legitimately not applicable or unavailable |

Failures are listed first, followed by warnings, manual checks, passes, and skipped checks. Ordering remains stable within a status group so new progressive results do not cause unnecessary movement. Filtering and search operate on the complete received result set. The presentation does not infer which individual failed result is critical because that information is not part of `CheckResult`.

The selected row uses a yellow `❯` marker and yellow check ID. Status colors remain semantic; selection must not recolor a failure as yellow in a way that hides its severity.

## Expansion and Keyboard Interaction

`Enter`, Space, or Right Arrow expands the selected finding. Left Arrow collapses it. Expansion is inline and may contain:

- full summary and status;
- plugin source and check ID;
- evidence items;
- why the issue matters when available;
- remediation;
- check duration or limitation metadata when available.

Long content wraps to the content column instead of being clipped. Continuation lines align beneath the finding text. The viewport keeps the selected finding visible when expansion changes its height.

Supported keys remain:

- Up/Down and `j`/`k`: move selection;
- Enter/Space/Right: expand;
- Left: collapse;
- `f`: cycle status filters;
- `/`: search;
- `y`: copy selected finding details;
- `r`: rerun;
- `?`: help;
- `q` or Escape: quit or request cancellation confirmation;
- Ctrl-C: cancel safely and return exit 130.

## Responsive Layout

The renderer accepts immutable TUI state and terminal dimensions. Layout decisions are deterministic:

- **Wide, 100 columns or more:** render the full header, progress meter, target, counts, metadata, and full shortcut bar within a readable maximum width.
- **Standard, 60–99 columns:** use the approved single-column layout and shorten optional metadata.
- **Compact, 40–59 columns:** shorten the title and footer, reduce progress width, and place verdict or target on a following line when necessary.
- **Constrained, below 40 columns or below 12 rows:** render a minimal navigable view with title, phase/verdict, selected finding, and compact help. Never crash or emit lines wider than the viewport.

Required information is removed only in this order: decorative spacing, optional metadata, progress meter, status counts. Verdict/run phase, selected finding, and quit/help affordances remain visible.

## Color and Accessibility

The Ready to Ship palette remains centralized in `DoctorTuiTheme`:

- yellow accent: ANSI 256 color 220;
- failure: red 196;
- pass: green 42;
- muted text: gray 245.

The design must remain understandable with `NO_COLOR`, `--color never`, limited terminals, and ASCII glyph fallback. Color never carries status alone. ANSI-aware measurement must be used for wrapping, clipping, borders, and progress meters.

## Presentation Architecture

The implementation keeps the existing Clean Architecture direction and `dart_tui` adapter. Responsibilities are split as follows:

```text
DoctorRun event stream
        ↓
DoctorTuiTeaModel / controller
        ↓ actions and immutable state
DoctorTuiState + DoctorTuiReducer
        ↓
DoctorTuiRenderer
        ├── HeaderPanel
        ├── ReadinessPanel
        ├── FindingsPanel
        ├── FindingDetails
        └── ShortcutBar
        ↓
dart_tui View / TerminalRuntime
```

- The controller maps application events and external effects; it does not render or score.
- `DoctorTuiState` owns presentation-only state, including viewport size, run phase, active plugin, progressive plugin counts, selection, expansion, filter, query, and notices.
- The reducer handles named actions and remains pure.
- The renderer and component renderers are pure functions of state, theme, and dimensions.
- `DoctorTuiTheme` is the only source of ANSI styling.
- `dart_tui` framework types stay inside the adapter.
- `TerminalRuntime` guarantees terminal restoration and remains independent of screen layout.

Component extraction should serve actual layout boundaries. Avoid a generic widget framework or abstractions with only one trivial call site.

## Error Handling

- An application execution error replaces the activity line with a clear error state and yields exit code 2 when no trustworthy report exists.
- Plugin/configuration diagnostics are visually separate from app findings.
- Partial findings remain inspectable after a plugin failure or cancellation.
- Resize events recompute layout without mutating domain results.
- Clipboard failures produce a non-fatal notice.
- All exits restore raw mode, cursor visibility, terminal title behavior, and alternate screen through the existing guarded runtime.

## Testing Strategy

### Pure state and reducer tests

- progressive start, plugin start, plugin completion, failure, final report, and cancellation transitions;
- selection stability as progressively received results are grouped;
- expansion/collapse, filters, search, resize, rerun, help, and cancellation;
- in-progress state never claims a readiness score, criticality, or final verdict.

### Renderer and component tests

- golden frames for running, partially complete, ready, not ready, diagnostic, cancelled, empty, and expanded states;
- widths below 40, 40, 60, 80, 100, and 120 columns;
- yellow color, no-color, and ASCII-glyph variants;
- visible line width never exceeds the viewport;
- semantic failure color survives selection;
- wrapped details remain aligned and selected content remains visible.

### Adapter and compatibility tests

- `DoctorRunEvent` streams update the visible frame progressively;
- JSON and non-TTY text output remain byte-compatible unless an existing fixture explicitly changes;
- normal quit returns the report exit code;
- untrustworthy execution errors return 2;
- Ctrl-C returns 130;
- terminal restoration succeeds for normal completion, exceptions, cancellation, and plugin crashes.

### Runtime validation

After automated tests pass, bundle or activate the CLI and run `ready-to-ship-flutter-app doctor` against the Chinesemate Flutter repository in a real terminal. Verify that the reported findings are useful, expansion content is readable, progressive updates do not flicker excessively, and terminal state is restored afterward.

## Acceptance Criteria

- An interactive doctor run opens immediately with the yellow framed identity panel.
- Plugin progress and findings appear progressively without presenting a provisional verdict as final.
- The final score, target, verdict, and counts are scannable before the findings list.
- Findings are keyboard navigable, searchable, filterable, expandable, and copyable.
- Failure severity remains visually clear when a row is selected, and a report-level critical blocker remains prominent.
- The layout remains usable from constrained terminals through wide terminals.
- `NO_COLOR`, ASCII fallback, JSON, non-TTY text, scoring, and exit-code behavior remain correct.
- The presentation remains split into pure state, reducer, renderer/components, theme, adapter, and terminal-runtime responsibilities.
- Automated tests pass, and a bundled runtime check against Chinesemate confirms the interactive experience.
