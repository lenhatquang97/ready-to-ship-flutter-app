import 'dart:io';

import 'package:ready_to_ship_core/ready_to_ship_core.dart';
import 'package:ready_to_ship_flutter_app/ready_to_ship_flutter_app.dart';
import 'package:ready_to_ship_flutter_app/src/presentation/tui/components/doctor_findings_panel.dart';
import 'package:ready_to_ship_flutter_app/src/presentation/tui/components/doctor_header_panel.dart';
import 'package:ready_to_ship_flutter_app/src/presentation/tui/components/doctor_readiness_panel.dart';
import 'package:ready_to_ship_flutter_app/src/presentation/tui/components/doctor_shortcut_bar.dart';
import 'package:ready_to_ship_plugin_sdk/ready_to_ship_plugin_sdk.dart';
import 'package:test/test.dart';

const _failure = CheckResult(
  checkId: 'android.signing',
  status: CheckStatus.fail,
  summary: 'Release uses debug signing and cannot be submitted safely.',
  evidence: ['Archive is signed with the debug certificate.'],
  remediation: 'Configure a protected upload key before release.',
  durationMilliseconds: 42,
  metadata: {'plugin': 'android', 'impact': 'Store submission is blocked.'},
);

const _warning = CheckResult(
  checkId: 'android.permissions',
  status: CheckStatus.warning,
  summary: 'Review sensitive permissions before Play Store submission.',
  evidence: ['Camera permission disclosure is incomplete.'],
  remediation: 'Document camera usage.',
  durationMilliseconds: 12,
  metadata: {'plugin': 'android', 'impact': 'Review delay.'},
);

const _pass = CheckResult(
  checkId: 'flutter.tests',
  status: CheckStatus.pass,
  summary: 'All release tests passed.',
);

const _report = DoctorReport(
  score: 82,
  threshold: 90,
  ready: false,
  hasCriticalFailure: true,
  categoryScores: {'flutter': 100, 'android': 50},
  results: [_failure, _warning, _pass],
);

DoctorTuiState get _runningState => DoctorTuiState(
  session: const DoctorSession(
    results: [_warning],
    expandedCheckIds: {'android.permissions'},
    running: true,
  ),
  progress: DoctorTuiProgress(
    pluginIds: const ['flutter_core', 'android_release', 'playbook'],
    activePluginIds: const {'playbook'},
    completedPluginIds: const {'flutter_core'},
  ),
  width: 80,
  height: 24,
  phase: DoctorTuiPhase.running,
);

DoctorTuiState get _notReadyState => DoctorTuiState(
  session: const DoctorSession(
    results: [_failure, _warning, _pass],
    expandedCheckIds: {'android.signing'},
  ),
  report: _report,
  width: 80,
  height: 24,
);

DoctorTuiState get _compactState => DoctorTuiState(
  session: const DoctorSession(
    results: [_failure],
    expandedCheckIds: {'android.signing'},
  ),
  report: _report,
  width: 40,
  height: 20,
);

DoctorTuiState get _constrainedState => DoctorTuiState(
  session: const DoctorSession(
    results: [
      CheckResult(
        checkId: 'android.signing',
        status: CheckStatus.fail,
        summary: 'Debug signing blocks release.',
        evidence: ['Debug certificate.'],
        remediation: 'Use upload key.',
      ),
    ],
    expandedCheckIds: {'android.signing'},
  ),
  report: const DoctorReport(
    score: 82,
    threshold: 90,
    ready: false,
    hasCriticalFailure: true,
    categoryScores: {},
    results: [],
  ),
  width: 35,
  height: 11,
);

void expectGolden(String name, String actual) {
  final expected = File(
    'packages/ready_to_ship_flutter_app/test/tui/goldens/$name.txt',
  ).readAsStringSync();
  expect('$actual\n', expected);
}

void main() {
  test('renders approved running and final frames', () {
    expectGolden(
      'framed_brief_running_80',
      renderDoctorFrame(_runningState, const DoctorTuiTheme(useColor: false)),
    );
    expectGolden(
      'framed_brief_not_ready_80',
      renderDoctorFrame(_notReadyState, const DoctorTuiTheme(useColor: false)),
    );
  });

  for (final (name, state) in [
    ('framed_brief_compact_40', _compactState),
    ('framed_brief_constrained_35', _constrainedState),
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
      expect(frame.split('\n'), hasLength(state.height));
    });
  }

  test('panel functions expose focused framed boundaries', () {
    final state = _notReadyState;
    final layout = DoctorTuiLayout.fromViewport(state.width, state.height);
    const theme = DoctorTuiTheme(useColor: false);

    expect(renderDoctorHeader(state, layout, theme), hasLength(3));
    expect(renderDoctorReadiness(state, layout, theme), [
      'NOT READY  Score 82.0% · Target 90.0% · critical blocker',
      'Counts  fail 1 · warn 1 · manual 0 · pass 1 · skip 0',
    ]);
    expect(renderDoctorFindings(state, layout, theme).selectedLine, 1);
    expect(renderDoctorShortcutBar(state, layout, theme), hasLength(3));
  });

  test('selected failure retains semantic status color', () {
    final frame = renderDoctorFrame(_notReadyState, const DoctorTuiTheme());
    expect(frame, contains('\x1B[38;5;220m❯\x1B[0m'));
    expect(frame, contains('\x1B[38;5;196m●\x1B[0m'));
  });

  test('expanded details fit a compact viewport', () {
    final frame = renderDoctorFrame(
      _compactState,
      const DoctorTuiTheme(useColor: false),
    );
    expect(frame, contains('Evidence'));
    expect(frame, contains('Fix'));
    expect(frame.split('\n').every((line) => visibleWidth(line) <= 40), isTrue);
  });

  test('reflows mandatory final readiness through the narrowest widths', () {
    for (final width in [20, 24, 34]) {
      final state = _notReadyState.copyWith(width: width, height: 30);
      final frame = renderDoctorFrame(
        state,
        const DoctorTuiTheme(useColor: false),
      );

      expect(frame, contains('NOT READY'), reason: 'width $width');
      expect(frame, contains('Score 82%'), reason: 'width $width');
      expect(frame, contains('Target 90%'), reason: 'width $width');
      expect(frame, contains('critical blocker'), reason: 'width $width');
      for (final count in ['F1', 'W1', 'M0', 'P1', 'S0']) {
        expect(frame, contains(count), reason: 'width $width');
      }
      expect(
        frame.split('\n').every((line) => visibleWidth(line) <= width),
        isTrue,
      );
      final readiness = renderDoctorReadiness(
        state,
        DoctorTuiLayout.fromViewport(width, state.height),
        const DoctorTuiTheme(),
      );
      expect(
        readiness.every((line) => visibleWidth(line) <= width),
        isTrue,
        reason: 'readiness width $width',
      );
    }

    final styled = renderDoctorFrame(
      _notReadyState.copyWith(width: 20, height: 30),
      const DoctorTuiTheme(),
    );
    expect(styled, contains('\x1B[38;5;196mNOT READY\x1B[0m'));
    expect(styled, contains('\x1B[38;5;196mScore 82%\x1B[0m'));
    expect(styled, contains('\x1B[38;5;196mTarget 90%\x1B[0m'));
    expect(styled, contains('\x1B[38;5;196mcritical blocker\x1B[0m'));
  });

  test('preserves critical final readiness in a minimum 20x8 frame', () {
    final state = _notReadyState.copyWith(width: 20, height: 8);
    final frame = renderDoctorFrame(
      state,
      const DoctorTuiTheme(useColor: false),
    );

    expect(frame.split('\n'), hasLength(8));
    expect(frame, contains('NOT READY'));
    expect(frame, contains('Score 82%'));
    expect(frame, contains('Target 90%'));
    expect(frame, contains('critical blocker'));
    for (final count in ['F1', 'W1', 'M0', 'P1', 'S0']) {
      expect(frame, contains(count));
    }
    expect(frame.split('\n').every((line) => visibleWidth(line) <= 20), isTrue);

    final readiness = renderDoctorReadiness(
      state,
      DoctorTuiLayout.fromViewport(state.width, state.height),
      const DoctorTuiTheme(useColor: false),
    );
    expect(
      readiness,
      containsAllInOrder(['NOT READY', 'Score 82%', 'Target 90%']),
    );
    expect(
      readiness.singleWhere((line) => line.startsWith('F1')),
      'F1 W1 M0 P1 S0',
    );

    final styledFrame = renderDoctorFrame(state, const DoctorTuiTheme());
    expect(styledFrame, contains('\x1B[38;5;196mNOT READY\x1B[0m'));
    expect(styledFrame, contains('\x1B[38;5;196mScore 82%\x1B[0m'));
    expect(styledFrame, contains('\x1B[38;5;196mTarget 90%\x1B[0m'));
    expect(styledFrame, contains('\x1B[38;5;245mF1 W1 M0 P1 S0\x1B[0m'));
  });

  test('preserves running progress in a minimum 20x8 frame', () {
    final state = _runningState.copyWith(width: 20, height: 8);
    final frame = renderDoctorFrame(
      state,
      const DoctorTuiTheme(useColor: false),
    );

    expect(frame.split('\n'), hasLength(8));
    expect(frame, contains('CHECKING'));
    expect(frame, contains('1/3'));
    expect(frame, contains('checking…'));
    expect(frame, contains('F0 W1 M0 P0 S0'));
    expect(frame.split('\n').every((line) => visibleWidth(line) <= 20), isTrue);
  });

  test('keeps running labels when active plugin metadata is long', () {
    final state = _runningState.copyWith(
      width: 40,
      height: 20,
      progress: DoctorTuiProgress(
        pluginIds: const [
          'android-release-signing-plugin',
          'policy-intelligence-plugin',
          'web-production-policy-plugin',
        ],
        activePluginIds: const {
          'android-release-signing-plugin',
          'policy-intelligence-plugin',
        },
        completedPluginIds: const {'web-production-policy-plugin'},
      ),
    );
    final frame = renderDoctorFrame(
      state,
      const DoctorTuiTheme(useColor: false),
    );

    expect(frame, contains('CHECKING'));
    expect(frame, contains('1/3'));
    expect(frame, contains('checking…'));
    expect(frame.split('\n').every((line) => visibleWidth(line) <= 40), isTrue);
    final readiness = renderDoctorReadiness(
      state,
      DoctorTuiLayout.fromViewport(state.width, state.height),
      const DoctorTuiTheme(),
    );
    expect(readiness.every((line) => visibleWidth(line) <= 40), isTrue);
  });

  test('renders an ASCII-only no-color frame when glyphs are disabled', () {
    final frame = renderDoctorFrame(
      _notReadyState,
      const DoctorTuiTheme(useColor: false, useGlyphs: false),
    );
    final runningFrame = renderDoctorFrame(
      _runningState.copyWith(width: 35, height: 14, showHelp: true),
      const DoctorTuiTheme(useColor: false, useGlyphs: false),
    );

    expect(frame.runes.every((rune) => rune <= 0x7f), isTrue);
    expect(runningFrame.runes.every((rune) => rune <= 0x7f), isTrue);
    expect(frame, contains('+----------------------------------+'));
    expect(frame, isNot(contains('\x1B[')));
  });

  test('renders diagnostics and cancellation without inventing a score', () {
    final state = DoctorTuiState(
      session: const DoctorSession(results: [_warning]),
      report: _report,
      phase: DoctorTuiPhase.cancelled,
      executionDiagnostics: const ['policy plugin exited early'],
      width: 80,
      height: 16,
    );
    final frame = renderDoctorFrame(
      state,
      const DoctorTuiTheme(useColor: false),
    );

    expect(frame, contains('CANCELLED'));
    expect(frame, contains('Diagnostics: policy plugin exited early'));
    expect(frame, isNot(contains('82')));
    expect(frame, isNot(contains('Score')));
  });

  test('renders empty filter results, help, and search context', () {
    final empty = DoctorTuiState(
      session: const DoctorSession(
        results: [_failure],
        filter: FindingFilter.manual,
      ),
      width: 60,
      height: 14,
      showHelp: true,
    );
    final searching = empty.copyWith(
      showHelp: false,
      searching: true,
      searchBuffer: 'sign',
    );

    final helpFrame = renderDoctorFrame(
      empty,
      const DoctorTuiTheme(useColor: false),
    );
    expect(helpFrame, contains('No findings match this view.'));
    expect(helpFrame, contains('HELP'));
    final searchFrame = renderDoctorFrame(
      searching,
      const DoctorTuiTheme(useColor: false),
    );
    expect(searchFrame, contains('/ sign_'));
    expect(searchFrame.split('\n'), hasLength(14));
  });

  test('keeps a selected rendered finding line visible while scrolling', () {
    final findings = List.generate(
      20,
      (index) => CheckResult(
        checkId: 'check.$index',
        status: CheckStatus.warning,
        summary:
            'Finding $index has enough text to use a rendered summary line.',
      ),
    );
    final frame = renderDoctorFrame(
      DoctorTuiState(
        session: DoctorSession(results: findings, selectedIndex: 19),
        width: 60,
        height: 12,
      ),
      const DoctorTuiTheme(useColor: false),
    );

    expect(frame, contains('❯ ▲ check.19'));
    expect(frame, contains('↑↓/jk move'));
    expect(frame.split('\n'), hasLength(12));
  });
}
