# Framed Brief Progressive TUI Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Replace the current compact doctor screen with the approved yellow Framed Brief dashboard, including progressive plugin updates, responsive layouts, expandable findings, and unchanged CI-safe output.

**Architecture:** Keep scoring and verdict calculation in core application code. Extend the pure doctor session only for stable severity ordering and selection, model progressive execution as immutable presentation state, render the screen through small pure components, and keep `dart_tui`, clipboard effects, and terminal lifecycle at the outer adapter boundary.

**Tech Stack:** Dart 3.11, `dart_tui` 1.x, Dart records and sealed classes, package:test, ANSI 256-color terminal output, existing Dart workspace packages.

## Global Constraints

- Preserve plugin protocol `1.0.0`, report schema `1.0.0`, scoring, threshold, critical-failure rules, lock behavior, and exit codes `0`/`1`/`2`.
- Confirmed cancellation exits `130` and always restores raw mode, cursor visibility, title behavior, and alternate screen.
- Running progress represents completed plugins; it must not claim a score, per-result criticality, or final verdict.
- Only `DoctorReport` supplies final score, threshold, verdict, and the report-level critical blocker flag.
- Use yellow `220`, red `196`, green `42`, and gray `245`; color never carries status alone.
- `NO_COLOR`, `--color never`, ASCII glyphs, JSON, and non-TTY text remain usable and deterministic.
- Do not change checks, plugin execution, project data, scoring, the plugin protocol, or the report schema.
- Do not add another TUI framework or move `dart_tui` types inward from the presentation adapter.

---

### Task 1: Stable Finding Ordering and Selection

**Files:**
- Modify: `packages/ready_to_ship_core/lib/src/domain/doctor_session.dart:24-126`
- Test: `packages/ready_to_ship_core/test/doctor_session_test.dart`

**Interfaces:**
- Consumes: existing `CheckResult`, `CheckStatus`, `DoctorSession`, and `ReplaceResultsIntent`.
- Produces: `SetSelectedExpansionIntent(bool expanded)`, severity-grouped `visibleFindings`, and result replacement that retains the selected check ID when still visible.

- [ ] **Step 1: Write failing ordering and identity tests**

```dart
test('groups severity while preserving arrival order within a group', () {
  final visible = const DoctorSession(results: [
    CheckResult(checkId: 'pass.1', status: CheckStatus.pass, summary: 'Pass'),
    CheckResult(checkId: 'warn.1', status: CheckStatus.warning, summary: 'Warn 1'),
    CheckResult(checkId: 'fail.1', status: CheckStatus.fail, summary: 'Fail'),
    CheckResult(checkId: 'warn.2', status: CheckStatus.warning, summary: 'Warn 2'),
    CheckResult(checkId: 'manual.1', status: CheckStatus.manual, summary: 'Manual'),
    CheckResult(checkId: 'skip.1', status: CheckStatus.skipped, summary: 'Skip'),
  ]).visibleFindings;
  expect(visible.map((result) => result.checkId), [
    'fail.1', 'warn.1', 'warn.2', 'manual.1', 'pass.1', 'skip.1',
  ]);
});

test('keeps selection on the same check when new results arrive', () {
  final session = const DoctorSession(results: results, selectedIndex: 1)
      .reduce(const ReplaceResultsIntent([
        ...results,
        CheckResult(
          checkId: 'android.new_failure',
          status: CheckStatus.fail,
          summary: 'New failure',
        ),
      ], running: true));
  expect(session.selectedFinding?.checkId, 'ios.warning');
});

test('sets selected expansion explicitly', () {
  var session = const DoctorSession(results: results);
  session = session.reduce(const SetSelectedExpansionIntent(true));
  expect(session.expandedCheckIds, {'android.signing'});
  session = session.reduce(const SetSelectedExpansionIntent(false));
  expect(session.expandedCheckIds, isEmpty);
});
```

- [ ] **Step 2: Run the focused test and verify RED**

```bash
dart test packages/ready_to_ship_core/test/doctor_session_test.dart
```

Expected: failures for ordering, selection reset, and the missing explicit expansion intent.

- [ ] **Step 3: Implement the pure session behavior**

Add `SetSelectedExpansionIntent`. Filter results as today, then use `results.indexed`, this rank function, and original index as the stable secondary sort:

```dart
int _statusRank(CheckStatus status) => switch (status) {
  CheckStatus.fail => 0,
  CheckStatus.warning => 1,
  CheckStatus.manual => 2,
  CheckStatus.pass => 3,
  CheckStatus.skipped => 4,
};
```

Route explicit expansion and replacement through these helpers:

```dart
DoctorSession _setSelectedExpansion(bool expanded) {
  final selected = selectedFinding;
  if (selected == null) return this;
  final next = {...expandedCheckIds};
  expanded ? next.add(selected.checkId) : next.remove(selected.checkId);
  return _copy(expandedCheckIds: next);
}

DoctorSession _replaceResults(List<CheckResult> results, bool running) {
  final selectedId = selectedFinding?.checkId;
  var next = _copy(results: results, selectedIndex: 0, running: running);
  if (selectedId == null) return next;
  final index = next.visibleFindings.indexWhere(
    (finding) => finding.checkId == selectedId,
  );
  if (index >= 0) next = next._copy(selectedIndex: index);
  return next;
}
```

- [ ] **Step 4: Format, test, and commit**

```bash
dart format packages/ready_to_ship_core/lib/src/domain/doctor_session.dart packages/ready_to_ship_core/test/doctor_session_test.dart
dart test packages/ready_to_ship_core/test
git add packages/ready_to_ship_core/lib/src/domain/doctor_session.dart packages/ready_to_ship_core/test/doctor_session_test.dart
git commit -m "refactor: stabilize progressive finding selection"
```

Expected: all core tests, including architecture boundaries, pass.

### Task 2: Progressive TUI State and Event Mapping

**Files:**
- Create: `packages/ready_to_ship_flutter_app/lib/src/presentation/tui/doctor_tui_progress.dart`
- Create: `packages/ready_to_ship_flutter_app/lib/src/presentation/tui/doctor_tui_events.dart`
- Modify: `packages/ready_to_ship_flutter_app/lib/src/presentation/tui/doctor_tui_state.dart:4-72`
- Modify: `packages/ready_to_ship_flutter_app/lib/ready_to_ship_flutter_app.dart`
- Test: `packages/ready_to_ship_flutter_app/test/tui/doctor_tui_events_test.dart`

**Interfaces:**
- Consumes: `DoctorRunEvent` and Task 1 session intents.
- Produces: immutable `DoctorTuiProgress`, `DoctorTuiPhase.cancelled`, `applyDoctorRunEvent(...)`, and `applyDoctorRunError(...)`.

- [ ] **Step 1: Write failing lifecycle tests**

```dart
test('tracks plugin progress without inventing a running report', () {
  var state = const DoctorTuiState(session: DoctorSession());
  state = applyDoctorRunEvent(
    state,
    const DoctorRunStarted(['flutter_core', 'android_release']),
  );
  state = applyDoctorRunEvent(state, const PluginRunStarted('flutter_core'));
  state = applyDoctorRunEvent(
    state,
    const PluginRunCompleted('flutter_core', [finding]),
  );
  expect(state.phase, DoctorTuiPhase.running);
  expect(state.progress.total, 2);
  expect(state.progress.finished, 1);
  expect(state.report, isNull);
  expect(state.session.results, [finding]);
});

test('keeps plugin diagnostics separate from findings', () {
  var state = const DoctorTuiState(session: DoctorSession());
  state = applyDoctorRunEvent(
    state,
    const DoctorRunStarted(['ios_release']),
  );
  state = applyDoctorRunEvent(
    state,
    const PluginRunFailed('ios_release', 'xcodebuild unavailable'),
  );
  expect(state.progress.failedPluginIds, {'ios_release'});
  expect(state.executionDiagnostics, ['ios_release: xcodebuild unavailable']);
  expect(state.session.results, isEmpty);
});

test('cancellation and stream errors have no trustworthy report', () {
  final cancelled = applyDoctorRunEvent(
    const DoctorTuiState(session: DoctorSession(running: true)),
    const DoctorRunCancelled(),
  );
  expect(cancelled.phase, DoctorTuiPhase.cancelled);
  expect(cancelled.report, isNull);
  final failed = applyDoctorRunError(cancelled, 'stream closed');
  expect(failed.phase, DoctorTuiPhase.error);
  expect(failed.executionDiagnostics.last, 'stream closed');
});

test('only completion installs the authoritative report', () {
  final state = applyDoctorRunEvent(
    const DoctorTuiState(session: DoctorSession(running: true)),
    const DoctorRunCompleted(report),
  );
  expect(state.phase, DoctorTuiPhase.complete);
  expect(state.report, same(report));
  expect(state.session.running, isFalse);
});
```

- [ ] **Step 2: Run the focused test and verify RED**

```bash
dart test packages/ready_to_ship_flutter_app/test/tui/doctor_tui_events_test.dart
```

Expected: missing progress and event-mapping APIs.

- [ ] **Step 3: Implement immutable progress**

```dart
final class DoctorTuiProgress {
  const DoctorTuiProgress({
    this.pluginIds = const [],
    this.activePluginIds = const {},
    this.completedPluginIds = const {},
    this.failedPluginIds = const {},
  });

  final List<String> pluginIds;
  final Set<String> activePluginIds;
  final Set<String> completedPluginIds;
  final Set<String> failedPluginIds;

  int get total => pluginIds.length;
  int get finished => {...completedPluginIds, ...failedPluginIds}.length;
  double get fraction => total == 0 ? 0 : finished / total;

  DoctorTuiProgress start(List<String> ids) => DoctorTuiProgress(
    pluginIds: List.unmodifiable(ids),
  );
  DoctorTuiProgress markStarted(String id) => _copy(
    activePluginIds: {...activePluginIds, id},
  );
  DoctorTuiProgress markCompleted(String id) => _copy(
    activePluginIds: {...activePluginIds}..remove(id),
    completedPluginIds: {...completedPluginIds, id},
  );
  DoctorTuiProgress markFailed(String id) => _copy(
    activePluginIds: {...activePluginIds}..remove(id),
    failedPluginIds: {...failedPluginIds, id},
  );

  DoctorTuiProgress _copy({
    Set<String>? activePluginIds,
    Set<String>? completedPluginIds,
    Set<String>? failedPluginIds,
  }) => DoctorTuiProgress(
    pluginIds: pluginIds,
    activePluginIds: activePluginIds ?? this.activePluginIds,
    completedPluginIds: completedPluginIds ?? this.completedPluginIds,
    failedPluginIds: failedPluginIds ?? this.failedPluginIds,
  );
}
```

Add `progress`, `executionDiagnostics`, their clear/copy options, and `cancelled` phase to `DoctorTuiState`.

- [ ] **Step 4: Move run-event transitions into a pure mapper**

Implement a switch over all six event variants. Required branches are:

```dart
DoctorRunStarted(:final pluginIds) => state.copyWith(
  phase: DoctorTuiPhase.running,
  clearReport: true,
  clearNotice: true,
  clearExecutionDiagnostics: true,
  progress: state.progress.start(pluginIds),
  session: state.session.reduce(const BeginRerunIntent()),
),
PluginRunCompleted(:final pluginId, :final results) => state.copyWith(
  progress: state.progress.markCompleted(pluginId),
  notice: 'Completed $pluginId.',
  session: state.session.reduce(
    ReplaceResultsIntent([...state.session.results, ...results], running: true),
  ),
),
PluginRunFailed(:final pluginId, :final diagnostic) => state.copyWith(
  progress: state.progress.markFailed(pluginId),
  executionDiagnostics: [
    ...state.executionDiagnostics,
    '$pluginId: $diagnostic',
  ],
  notice: '$pluginId could not complete.',
),
DoctorRunCompleted(:final report) => state.copyWith(
  phase: DoctorTuiPhase.complete,
  report: report,
  executionDiagnostics: report.diagnostics,
  session: state.session.reduce(ReplaceResultsIntent(report.results)),
),
DoctorRunCancelled() => state.copyWith(
  phase: DoctorTuiPhase.cancelled,
  clearReport: true,
  session: state.session.reduce(ReplaceResultsIntent(state.session.results)),
),
```

`PluginRunStarted` marks the plugin active. `applyDoctorRunError` sets `error`, clears the report, stops the session, and appends the error diagnostic. Export both new files.

- [ ] **Step 5: Format, test, and commit**

```bash
dart format packages/ready_to_ship_flutter_app/lib/src/presentation/tui packages/ready_to_ship_flutter_app/test/tui/doctor_tui_events_test.dart
dart test packages/ready_to_ship_flutter_app/test/tui/doctor_tui_events_test.dart packages/ready_to_ship_flutter_app/test/tui/doctor_tui_reducer_test.dart
git add packages/ready_to_ship_flutter_app/lib/src/presentation/tui packages/ready_to_ship_flutter_app/lib/ready_to_ship_flutter_app.dart packages/ready_to_ship_flutter_app/test/tui/doctor_tui_events_test.dart
git commit -m "feat: model progressive doctor TUI state"
```

### Task 3: Responsive Layout Primitives and Theme

**Files:**
- Create: `packages/ready_to_ship_flutter_app/lib/src/presentation/tui/doctor_tui_layout.dart`
- Create: `packages/ready_to_ship_flutter_app/lib/src/presentation/tui/doctor_tui_text.dart`
- Modify: `packages/ready_to_ship_flutter_app/lib/src/presentation/tui/doctor_tui_theme.dart`
- Modify: `packages/ready_to_ship_flutter_app/lib/ready_to_ship_flutter_app.dart`
- Test: `packages/ready_to_ship_flutter_app/test/tui/doctor_tui_layout_test.dart`

**Interfaces:**
- Produces: `DoctorTuiDensity`, `DoctorTuiLayout.fromViewport`, `stripAnsi`, `visibleWidth`, `clipVisible`, `wrapText`, semantic styles, and Unicode/ASCII glyph getters.

- [ ] **Step 1: Write failing layout tests**

```dart
test('selects deterministic density and caps readable width', () {
  expect(DoctorTuiLayout.fromViewport(120, 30).density, DoctorTuiDensity.wide);
  expect(DoctorTuiLayout.fromViewport(80, 24).density, DoctorTuiDensity.standard);
  expect(DoctorTuiLayout.fromViewport(50, 18).density, DoctorTuiDensity.compact);
  expect(DoctorTuiLayout.fromViewport(35, 10).density, DoctorTuiDensity.constrained);
  expect(DoctorTuiLayout.fromViewport(140, 30).contentWidth, 96);
});

test('measures ANSI and wraps plain text within width', () {
  const colored = '\x1B[38;5;220mReady\x1B[0m';
  expect(visibleWidth(colored), 5);
  expect(stripAnsi(colored), 'Ready');
  expect(wrapText('camera and microphone disclosure', 12), [
    'camera and', 'microphone', 'disclosure',
  ]);
  expect(clipVisible('android.extremely_long_identifier', 12), 'android.ext…');
});
```

- [ ] **Step 2: Run tests and verify RED**

```bash
dart test packages/ready_to_ship_flutter_app/test/tui/doctor_tui_layout_test.dart
```

- [ ] **Step 3: Implement the exact breakpoints**

```dart
enum DoctorTuiDensity { constrained, compact, standard, wide }

factory DoctorTuiLayout.fromViewport(int width, int height) {
  final safeWidth = width.clamp(20, 500);
  final safeHeight = height.clamp(8, 200);
  final density = safeWidth < 40 || safeHeight < 12
      ? DoctorTuiDensity.constrained
      : safeWidth < 60
      ? DoctorTuiDensity.compact
      : safeWidth < 100
      ? DoctorTuiDensity.standard
      : DoctorTuiDensity.wide;
  return DoctorTuiLayout(
    viewportWidth: safeWidth,
    viewportHeight: safeHeight,
    contentWidth: math.min(safeWidth, 96),
    density: density,
  );
}
```

Use `RegExp(r'\x1B\[[0-9;]*m')` for ANSI stripping. `clipVisible` appends `…`; `wrapText` splits on whitespace and clips tokens that cannot fit.

- [ ] **Step 4: Centralize styles and glyphs**

```dart
String strong(String value) => useColor ? '\x1B[1m$value\x1B[0m' : value;
String get sparkle => useGlyphs ? '✦' : '*';
String get selected => useGlyphs ? '❯' : '>';
String get failure => useGlyphs ? '●' : 'x';
String get warning => useGlyphs ? '▲' : '!';
String get manual => useGlyphs ? '◆' : '?';
String get passed => useGlyphs ? '✓' : '+';
String get skipped => useGlyphs ? '–' : '-';
String get horizontal => useGlyphs ? '─' : '-';
```

Retain accent `220`, danger `196`, success `42`, and muted `245`.

Export `doctor_tui_layout.dart` and `doctor_tui_text.dart` from `ready_to_ship_flutter_app.dart`; keep component files internal.

- [ ] **Step 5: Format, test, and commit**

```bash
dart format packages/ready_to_ship_flutter_app/lib/src/presentation/tui packages/ready_to_ship_flutter_app/test/tui/doctor_tui_layout_test.dart
dart test packages/ready_to_ship_flutter_app/test/tui/doctor_tui_layout_test.dart
git add packages/ready_to_ship_flutter_app/lib/src/presentation/tui packages/ready_to_ship_flutter_app/test/tui/doctor_tui_layout_test.dart
git commit -m "feat: add responsive TUI layout primitives"
```

### Task 4: Framed Brief Rendering Components

**Files:**
- Create: `packages/ready_to_ship_flutter_app/lib/src/presentation/tui/components/doctor_header_panel.dart`
- Create: `packages/ready_to_ship_flutter_app/lib/src/presentation/tui/components/doctor_readiness_panel.dart`
- Create: `packages/ready_to_ship_flutter_app/lib/src/presentation/tui/components/doctor_findings_panel.dart`
- Create: `packages/ready_to_ship_flutter_app/lib/src/presentation/tui/components/doctor_shortcut_bar.dart`
- Rewrite: `packages/ready_to_ship_flutter_app/lib/src/presentation/tui/doctor_tui_view.dart`
- Rewrite: `packages/ready_to_ship_flutter_app/test/tui/doctor_tui_view_test.dart`
- Create: `packages/ready_to_ship_flutter_app/test/tui/goldens/framed_brief_running_80.txt`
- Create: `packages/ready_to_ship_flutter_app/test/tui/goldens/framed_brief_not_ready_80.txt`
- Create: `packages/ready_to_ship_flutter_app/test/tui/goldens/framed_brief_compact_40.txt`
- Create: `packages/ready_to_ship_flutter_app/test/tui/goldens/framed_brief_constrained_35.txt`

**Interfaces:**
- Produces pure panel functions, `DoctorFindingsBlock(lines, selectedLine)`, and the existing `renderDoctorFrame(state, theme)` API.

- [ ] **Step 1: Write failing golden and invariant tests**

```dart
void expectGolden(String name, String actual) {
  final expected = File(
    'packages/ready_to_ship_flutter_app/test/tui/goldens/$name.txt',
  ).readAsStringSync();
  expect('$actual\n', expected);
}

test('renders approved running and final frames', () {
  expectGolden(
    'framed_brief_running_80',
    renderDoctorFrame(runningState, const DoctorTuiTheme(useColor: false)),
  );
  expectGolden(
    'framed_brief_not_ready_80',
    renderDoctorFrame(notReadyState, const DoctorTuiTheme(useColor: false)),
  );
});

for (final (name, state) in [
  ('framed_brief_compact_40', compactState),
  ('framed_brief_constrained_35', constrainedState),
]) {
  test('renders $name within its viewport', () {
    final frame = renderDoctorFrame(
      state,
      const DoctorTuiTheme(useColor: false),
    );
    expectGolden(name, frame);
    expect(
      frame.split('\n').every((line) => visibleWidth(line) <= state.width),
      isTrue,
    );
  });
}

test('selected failure retains semantic status color', () {
  final frame = renderDoctorFrame(notReadyState, const DoctorTuiTheme());
  expect(frame, contains('\x1B[38;5;220m❯\x1B[0m'));
  expect(frame, contains('\x1B[38;5;196m●\x1B[0m'));
});

test('expanded details fit a compact viewport', () {
  final frame = renderDoctorFrame(
    expandedLongState,
    const DoctorTuiTheme(useColor: false),
  );
  expect(frame, contains('Evidence'));
  expect(frame, contains('Fix'));
  expect(frame.split('\n').every((line) => visibleWidth(line) <= 40), isTrue);
});
```

Add complete-frame golden cases for 40 columns and a below-40/below-12 constrained viewport. Add focused cases for ASCII glyphs, no color, diagnostics, cancellation, empty filter results, help, and search.

- [ ] **Step 2: Run the view test and verify RED**

```bash
dart test packages/ready_to_ship_flutter_app/test/tui/doctor_tui_view_test.dart
```

- [ ] **Step 3: Implement panel boundaries**

Use these exact signatures:

```dart
List<String> renderDoctorHeader(
  DoctorTuiState state,
  DoctorTuiLayout layout,
  DoctorTuiTheme theme,
);

List<String> renderDoctorReadiness(
  DoctorTuiState state,
  DoctorTuiLayout layout,
  DoctorTuiTheme theme,
);

final class DoctorFindingsBlock {
  const DoctorFindingsBlock({required this.lines, required this.selectedLine});
  final List<String> lines;
  final int selectedLine;
}

DoctorFindingsBlock renderDoctorFindings(
  DoctorTuiState state,
  DoctorTuiLayout layout,
  DoctorTuiTheme theme,
);

List<String> renderDoctorShortcutBar(
  DoctorTuiState state,
  DoctorTuiLayout layout,
  DoctorTuiTheme theme,
);
```

Header rules: standard/wide uses a yellow rounded border around `✦ Ready to Ship · Flutter Doctor`; compact uses `✦ Ready to Ship`; constrained uses one unbordered line.

Readiness rules: running shows `CHECKING`, plugin fraction, active plugins, and `checking…`; complete uses only `DoctorReport` for score, target, `READY`/`NOT READY`, and `critical blocker`. Cancelled/error never show a score. Status counts come only from received results.

Finding rules: red failure glyph, yellow warning/manual glyphs, green pass glyph, muted skipped glyph; yellow focus marker and selected ID; wrapped summary; inline `Plugin`, `Evidence`, `Impact`, `Fix`, and `Duration` only when available. Read optional plugin/impact strings from result metadata without changing protocol types.

Footer rules: full shortcuts at 60+ columns, `jk move · enter inspect · ? help · q quit` at 40–59, and `jk · enter · ? · q` when constrained.

- [ ] **Step 4: Compose panels and scroll by rendered line**

`doctor_tui_view.dart` must only calculate layout, combine panel lines, reserve footer space, keep `DoctorFindingsBlock.selectedLine` visible, pad unused body rows, and clip the final safety boundary. It must return at most `state.height` lines with every visible line at most `state.width`.

- [ ] **Step 5: Add and manually review exact no-color goldens**

Each golden must include the framed or constrained title, readiness phase/verdict, plugin progress or final score, target when final, counts, findings heading, selected marker, wrapped summary/details, separator, shortcuts, and trailing viewport rows. Golden files contain no ANSI bytes.

- [ ] **Step 6: Format, test, and commit**

```bash
dart format packages/ready_to_ship_flutter_app/lib/src/presentation/tui packages/ready_to_ship_flutter_app/test/tui/doctor_tui_view_test.dart
dart test packages/ready_to_ship_flutter_app/test/tui/doctor_tui_layout_test.dart packages/ready_to_ship_flutter_app/test/tui/doctor_tui_view_test.dart
git add packages/ready_to_ship_flutter_app/lib/src/presentation/tui packages/ready_to_ship_flutter_app/test/tui/doctor_tui_view_test.dart packages/ready_to_ship_flutter_app/test/tui/goldens
git commit -m "feat: render framed brief doctor dashboard"
```

Expected: goldens match, long details wrap, semantic selection colors pass, and no line exceeds the viewport.

### Task 5: Keyboard and dart_tui Adapter Integration

**Files:**
- Modify: `packages/ready_to_ship_flutter_app/lib/src/presentation/tui/doctor_keymap.dart:23-34`
- Modify: `packages/ready_to_ship_flutter_app/lib/src/presentation/tui/doctor_tui_reducer.dart:13-142`
- Modify: `packages/ready_to_ship_flutter_app/lib/src/presentation/tui/dart_tui_app.dart:15-207`
- Modify: `packages/ready_to_ship_flutter_app/test/tui/doctor_tui_reducer_test.dart`
- Modify: `packages/ready_to_ship_flutter_app/test/tui/dart_tui_adapter_test.dart`
- Verify: `packages/ready_to_ship_flutter_app/test/tui/terminal_process_exit_test.dart`
- Verify: `packages/ready_to_ship_flutter_app/test/tui/terminal_restoration_test.dart`

**Interfaces:**
- Produces: `SetExpansionTuiAction(bool expanded)`, Right Arrow expansion, Left Arrow collapse, and adapter delegation to the pure event mapper.

- [ ] **Step 1: Write failing interaction tests**

```dart
test('right expands and left collapses', () {
  var state = DoctorTuiState(session: const DoctorSession(results: results));
  state = reduceDoctorTui(state, mapDoctorKey('right', state));
  expect(state.session.expandedCheckIds, {'android.signing'});
  state = reduceDoctorTui(state, mapDoctorKey('left', state));
  expect(state.session.expandedCheckIds, isEmpty);
});

test('adapter exposes progressive plugin state', () {
  final started = model().update(const DoctorRunEventMsg(
    DoctorRunStarted(['flutter_core', 'android_release']),
  )).$1 as DoctorTuiTeaModel;
  final completed = started.update(const DoctorRunEventMsg(
    PluginRunCompleted('flutter_core', [finding]),
  )).$1 as DoctorTuiTeaModel;
  expect(completed.state.progress.finished, 1);
  expect(completed.state.report, isNull);
});
```

Add an adapter error test asserting `DoctorTuiPhase.error`, a null report, and the retained diagnostic.

- [ ] **Step 2: Run focused tests and verify RED**

```bash
dart test packages/ready_to_ship_flutter_app/test/tui/doctor_tui_reducer_test.dart packages/ready_to_ship_flutter_app/test/tui/dart_tui_adapter_test.dart
```

- [ ] **Step 3: Implement explicit arrow behavior**

```dart
final class SetExpansionTuiAction extends DoctorTuiAction {
  const SetExpansionTuiAction(this.expanded);
  final bool expanded;
}
```

Map `right` to `SetExpansionTuiAction(true)`, `left` to `SetExpansionTuiAction(false)`, and reduce it through `SetSelectedExpansionIntent(expanded)`. Keep Enter/Space as toggles.

- [ ] **Step 4: Thin the adapter**

Replace private transition logic with:

```dart
if (msg case DoctorRunEventMsg(:final event)) {
  return (_next(applyDoctorRunEvent(state, event)), null);
}
if (msg case DoctorRunErrorMsg(:final message)) {
  return (_next(applyDoctorRunError(state, message)), null);
}
```

Delete `_applyEvent`. Keep rerun, clipboard, cancel, exit code, alt screen, hidden cursor, direct stdin, and `runGuarded` behavior unchanged.

- [ ] **Step 5: Format, run all TUI tests, and commit**

```bash
dart format packages/ready_to_ship_flutter_app/lib/src/presentation/tui packages/ready_to_ship_flutter_app/test/tui
dart test packages/ready_to_ship_flutter_app/test/tui
git add packages/ready_to_ship_flutter_app/lib/src/presentation/tui packages/ready_to_ship_flutter_app/test/tui
git commit -m "feat: integrate progressive framed doctor TUI"
```

Expected: adapter, process exit, and terminal restoration tests all pass.

### Task 6: Compatibility, Documentation, and Chinesemate Validation

**Files:**
- Modify: `packages/ready_to_ship_flutter_app/README.md`
- Modify: `packages/ready_to_ship_flutter_app/CHANGELOG.md`
- Modify only for missing coverage: `packages/ready_to_ship_flutter_app/test/presentation_selection_test.dart`
- Modify only for missing coverage: `packages/ready_to_ship_flutter_app/test/cli_test.dart`
- Verify: `packages/ready_to_ship_flutter_app/test/integration_cli_test.dart`
- Verify: `.github/workflows/ci.yml`

**Interfaces:**
- Consumes: completed CLI and `/Users/quangle/FlutterProjects/chinesemate`.
- Produces: updated usage documentation, compiled executable smoke results, and compatibility evidence.

- [ ] **Step 1: Confirm compatibility tests express the boundaries**

Tests must prove JSON always bypasses TUI, non-interactive text selects the text presenter, `NO_COLOR` is respected, and piped text contains neither `\x1B[?1049` nor `\x1B[?25`.

```bash
dart test packages/ready_to_ship_flutter_app/test/presentation_selection_test.dart packages/ready_to_ship_flutter_app/test/cli_test.dart packages/ready_to_ship_flutter_app/test/integration_cli_test.dart
```

- [ ] **Step 2: Update documentation**

Document the framed header, progressive plugin meter, final-score semantics, responsive modes, status glyphs, and keys. Include:

```bash
ready-to-ship-flutter-app doctor
ready-to-ship-flutter-app doctor --no-tui
ready-to-ship-flutter-app doctor --format json
ready-to-ship-flutter-app doctor --color never
```

Add a changelog entry without claiming scoring or plugin-check changes.

- [ ] **Step 3: Run the repository verification gate**

```bash
dart format --output=none --set-exit-if-changed .
dart analyze
dart test packages/ready_to_ship_core/test packages/ready_to_ship_plugin_sdk/test packages/ready_to_ship_flutter_app/test plugins/*/test
```

Expected: formatting and analysis exit 0; all workspace tests pass.

- [ ] **Step 4: Bundle the CLI**

```bash
mkdir -p build
dart compile exe packages/ready_to_ship_flutter_app/bin/ready_to_ship_flutter_app.dart -o build/ready-to-ship-flutter-app
```

Expected: the executable is created. Do not commit it.

- [ ] **Step 5: Validate deterministic output against Chinesemate**

Run from `/Users/quangle/FlutterProjects/chinesemate`:

```bash
/Users/quangle/ready-to-ship-flutter-app/build/ready-to-ship-flutter-app doctor --no-tui --color never --offline
/Users/quangle/ready-to-ship-flutter-app/build/ready-to-ship-flutter-app doctor --format json --offline
```

Expected: exit 0 or 1 for a trustworthy report, useful Flutter/Android/iOS findings, valid JSON, and no TUI control sequences. Investigate exit 2 before continuing.

- [ ] **Step 6: Validate the interactive PTY against Chinesemate**

```bash
/Users/quangle/ready-to-ship-flutter-app/build/ready-to-ship-flutter-app doctor --offline
```

Verify the framed title appears immediately; plugin progress and findings update; `j/k`, arrows, Enter, `/`, `f`, `?`, and `q` work; final score appears only after the report; long evidence wraps; the prompt and cursor restore after exit.

- [ ] **Step 7: Commit documentation, re-run the gate, and push main**

```bash
git add packages/ready_to_ship_flutter_app/README.md packages/ready_to_ship_flutter_app/CHANGELOG.md
git diff --cached --check
git commit -m "docs: document framed doctor experience"
dart format --output=none --set-exit-if-changed .
dart analyze
dart test packages/ready_to_ship_core/test packages/ready_to_ship_plugin_sdk/test packages/ready_to_ship_flutter_app/test plugins/*/test
git status --short
git push origin main
```

Stage compatibility tests too only if they changed. Expected: verification passes immediately before push and `origin/main` advances.
