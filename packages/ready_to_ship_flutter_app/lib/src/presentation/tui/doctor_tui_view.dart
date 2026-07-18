import 'package:ready_to_ship_plugin_sdk/ready_to_ship_plugin_sdk.dart';

import 'doctor_tui_state.dart';
import 'doctor_tui_text.dart';
import 'doctor_tui_theme.dart';

String renderDoctorFrame(DoctorTuiState state, DoctorTuiTheme theme) {
  final width = state.width;
  final report = state.report;
  final header = <String>[
    theme.accent('${theme.brandMark} READY TO SHIP'),
    _headerStatus(state, report, theme),
    '',
    _filterLine(state, theme),
  ];

  final findings = state.session.visibleFindings;
  final body = <String>[];
  var selectedBodyLine = 0;
  if (state.session.running && findings.isEmpty) {
    body.add(theme.accent('  Running production checks${theme.ellipsis}'));
  } else if (findings.isEmpty) {
    body.add(theme.muted('  No findings match this view.'));
  } else {
    for (var index = 0; index < findings.length; index++) {
      final finding = findings[index];
      final selected = index == state.session.selectedIndex;
      if (selected) selectedBodyLine = body.length;
      body.add(_findingLine(finding, selected, theme));
      if (state.session.expandedCheckIds.contains(finding.checkId)) {
        body.addAll(_details(finding, width, theme));
      }
    }
  }

  final context = <String>[];
  if (state.showHelp) {
    context.addAll([
      theme.accent('KEYBOARD HELP'),
      theme.helpNavigationHint,
      '  y copy       r rerun        ? help     q quit',
    ]);
  } else if (state.showCancelConfirmation) {
    context.add(theme.danger('Cancel the active doctor run? [y/N]'));
  } else if (state.searching) {
    context.add(theme.accent('/ ${state.searchBuffer}_'));
  } else if (state.notice != null) {
    context.add(theme.muted(state.notice!));
  }

  final tail = <String>[...context, '', theme.muted(_footer(width, theme))];
  final bodyHeight = (state.height - header.length - tail.length).clamp(
    1,
    state.height,
  );
  final maxStart = (body.length - bodyHeight).clamp(0, body.length);
  final start = (selectedBodyLine - bodyHeight + 1).clamp(0, maxStart);
  final visibleBody = body.skip(start).take(bodyHeight).toList();
  while (visibleBody.length < bodyHeight) {
    visibleBody.add('');
  }
  final lines = [...header, ...visibleBody, ...tail];
  return lines
      .take(state.height)
      .map((line) => _clip(line, width, theme))
      .join('\n');
}

String _headerStatus(
  DoctorTuiState state,
  DoctorReport? report,
  DoctorTuiTheme theme,
) {
  if (state.session.running) {
    return theme.accent('Checking your release${theme.ellipsis}');
  }
  if (report == null) return theme.muted('Waiting for results');
  final verdict = report.ready ? 'READY' : 'NOT READY';
  final label = '${report.score.toStringAsFixed(1)}%${theme.separator}$verdict';
  return report.ready ? theme.success(label) : theme.danger(label);
}

String _filterLine(DoctorTuiState state, DoctorTuiTheme theme) {
  final query = state.session.query.isEmpty
      ? ''
      : '${theme.separator}${theme.quote(state.session.query)}';
  return theme.muted(
    'Findings ${state.session.visibleFindings.length}/${state.session.results.length}'
    '${theme.separator}${state.session.filter.name}$query',
  );
}

String _findingLine(CheckResult finding, bool selected, DoctorTuiTheme theme) {
  final focus = selected ? theme.selected : ' ';
  final status = switch (finding.status) {
    CheckStatus.pass => 'PASS',
    CheckStatus.warning => 'WARN',
    CheckStatus.fail => 'FAIL',
    CheckStatus.skipped => 'SKIP',
    CheckStatus.manual => 'MANUAL',
  };
  final line = '$focus ${finding.checkId}  [$status] ${finding.summary}';
  if (selected) return theme.accent(line);
  return switch (finding.status) {
    CheckStatus.fail => theme.danger(line),
    CheckStatus.pass => theme.success(line),
    _ => line,
  };
}

Iterable<String> _details(
  CheckResult finding,
  int width,
  DoctorTuiTheme theme,
) sync* {
  for (final evidence in finding.evidence) {
    yield theme.muted('    Evidence: $evidence');
  }
  if (finding.remediation case final remediation?) {
    yield '    Fix: $remediation';
  }
  if (finding.evidence.isEmpty && finding.remediation == null) {
    yield theme.muted('    No additional evidence.');
  }
}

String _footer(int width, DoctorTuiTheme theme) =>
    width < 55 ? theme.compactFooterHint : theme.fullFooterHint;

String _clip(String value, int width, DoctorTuiTheme theme) {
  if (visibleWidth(value) <= width) return value;
  return clipVisible(value, width, ellipsis: theme.ellipsis);
}
