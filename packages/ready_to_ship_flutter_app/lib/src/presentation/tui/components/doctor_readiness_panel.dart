import 'package:ready_to_ship_plugin_sdk/ready_to_ship_plugin_sdk.dart';

import '../doctor_tui_layout.dart';
import '../doctor_tui_state.dart';
import '../doctor_tui_text.dart';
import '../doctor_tui_theme.dart';

List<String> renderDoctorReadiness(
  DoctorTuiState state,
  DoctorTuiLayout layout,
  DoctorTuiTheme theme, {
  bool minimumHeight = false,
}) {
  if (minimumHeight) return _minimumHeightLines(state, layout, theme);

  final lines = switch (state.phase) {
    DoctorTuiPhase.running => _runningLines(state, layout, theme),
    DoctorTuiPhase.complete => _completeLines(state, layout, theme),
    DoctorTuiPhase.cancelled => [theme.muted('CANCELLED')],
    DoctorTuiPhase.error => [theme.danger('ERROR')],
    DoctorTuiPhase.idle => [theme.muted('WAITING')],
  };

  final width = layout.contentWidth;
  for (final diagnostic in state.executionDiagnostics) {
    lines.addAll(_labeledLines('Diagnostics', diagnostic, width, theme));
  }
  if (state.phase != DoctorTuiPhase.running) {
    final compactCounts = _compactCounts(state.session.results);
    if (state.phase == DoctorTuiPhase.complete &&
        layout.density == DoctorTuiDensity.constrained &&
        state.report?.hasCriticalFailure == true) {
      final combined = 'critical blocker${theme.separator}$compactCounts';
      if (visibleWidth(combined) <= width) {
        final blockerIndex = lines.indexWhere(
          (line) => stripAnsi(line) == 'critical blocker',
        );
        lines[blockerIndex] =
            '${theme.danger('critical blocker')}'
            '${theme.separator}${theme.muted(compactCounts)}';
      } else {
        lines.addAll(_countsLines(state.session.results, layout, theme));
      }
    } else {
      lines.addAll(_countsLines(state.session.results, layout, theme));
    }
  }
  return lines;
}

List<String> _minimumHeightLines(
  DoctorTuiState state,
  DoctorTuiLayout layout,
  DoctorTuiTheme theme,
) => switch (state.phase) {
  DoctorTuiPhase.running => [
    theme.accent(
      clipVisible(
        'CHECKING${theme.separator}'
        '${state.progress.finished}/${state.progress.total}',
        layout.contentWidth,
        ellipsis: theme.ellipsis,
      ),
    ),
  ],
  DoctorTuiPhase.complete => _minimumCompleteLines(state, layout, theme),
  DoctorTuiPhase.cancelled => [theme.muted('CANCELLED')],
  DoctorTuiPhase.error => [theme.danger('ERROR')],
  DoctorTuiPhase.idle => [theme.muted('WAITING')],
};

List<String> _minimumCompleteLines(
  DoctorTuiState state,
  DoctorTuiLayout layout,
  DoctorTuiTheme theme,
) {
  final report = state.report;
  if (report == null) return [theme.muted('WAITING')];
  final verdict = report.ready ? 'READY' : 'NOT READY';
  final status = report.ready ? theme.success : theme.danger;
  final scoreAndTarget =
      '$verdict${theme.separator}'
      '${_shortPercent(report.score)}/${_shortPercent(report.threshold)}%';
  return [
    status(
      clipVisible(
        scoreAndTarget,
        layout.contentWidth,
        ellipsis: theme.ellipsis,
      ),
    ),
    if (report.hasCriticalFailure) theme.danger('critical blocker'),
  ];
}

List<String> _runningLines(
  DoctorTuiState state,
  DoctorTuiLayout layout,
  DoctorTuiTheme theme,
) {
  final progress = state.progress;
  final active = progress.activePluginIds.map(sanitizeTerminalText).toList()
    ..sort();
  final activeLabel = active.isEmpty ? 'none' : active.join(', ');
  final completed =
      progress.completedPluginIds.map(sanitizeTerminalText).toList()..sort();
  final failed = progress.failedPluginIds.map(sanitizeTerminalText).toList()
    ..sort();
  final fraction = '${progress.finished}/${progress.total} plugins';
  final checking = 'checking${theme.ellipsis}';
  final width = layout.contentWidth;
  final heading = layout.density == DoctorTuiDensity.constrained
      ? 'CHECKING${theme.separator}$fraction'
      : 'CHECKING  $fraction';
  final lines = <String>[];

  if (visibleWidth(heading) <= width) {
    lines.add(theme.accent(heading));
  } else {
    lines.add(theme.accent('CHECKING'));
    lines.add(theme.accent('Plugins ${progress.finished}/${progress.total}'));
  }

  final activeAndChecking = 'Active: $activeLabel${theme.separator}$checking';
  if (visibleWidth(activeAndChecking) <= width) {
    lines.add(activeAndChecking);
  } else {
    lines.add(
      clipVisible('Active: $activeLabel', width, ellipsis: theme.ellipsis),
    );
    lines.add(theme.accent(checking));
  }
  lines.addAll(
    _pluginStatusLines(
      label: 'Done',
      ids: completed,
      width: width,
      theme: theme,
    ),
  );
  lines.addAll(
    _pluginStatusLines(
      label: 'Failed',
      ids: failed,
      width: width,
      theme: theme,
    ),
  );
  lines.addAll(_countsLines(state.session.results, layout, theme));
  return lines;
}

List<String> _pluginStatusLines({
  required String label,
  required List<String> ids,
  required int width,
  required DoctorTuiTheme theme,
}) {
  if (ids.isEmpty) return const [];
  return [
    theme.muted(
      clipVisible('$label: ${ids.join(', ')}', width, ellipsis: theme.ellipsis),
    ),
  ];
}

List<String> _completeLines(
  DoctorTuiState state,
  DoctorTuiLayout layout,
  DoctorTuiTheme theme,
) {
  final report = state.report;
  if (report == null) return [theme.muted('WAITING')];

  final verdict = report.ready ? 'READY' : 'NOT READY';
  final status = report.ready ? theme.success : theme.danger;
  if (layout.density == DoctorTuiDensity.standard ||
      layout.density == DoctorTuiDensity.wide) {
    final blocker = report.hasCriticalFailure
        ? '${theme.separator}critical blocker'
        : '';
    return [
      status(
        '$verdict  Score ${report.score.toStringAsFixed(1)}%'
        '${theme.separator}Target ${report.threshold.toStringAsFixed(1)}%'
        '$blocker',
      ),
    ];
  }

  final lines = [
    '$verdict${theme.separator}Score ${_shortPercent(report.score)}%'
        '${theme.separator}Target ${_shortPercent(report.threshold)}%',
  ];
  final reflowed = visibleWidth(lines.single) <= layout.contentWidth
      ? [status(lines.single)]
      : [
          status(verdict),
          status('Score ${_shortPercent(report.score)}%'),
          status('Target ${_shortPercent(report.threshold)}%'),
        ];
  if (report.hasCriticalFailure) {
    reflowed.add(theme.danger('critical blocker'));
  }
  return reflowed;
}

List<String> _countsLines(
  List<CheckResult> results,
  DoctorTuiLayout layout,
  DoctorTuiTheme theme,
) {
  final counts = _statusCounts(results);
  final failures = counts.$1;
  final warnings = counts.$2;
  final manual = counts.$3;
  final passes = counts.$4;
  final skipped = counts.$5;
  final compactCounts = _compactCounts(results);

  final countsText =
      layout.density == DoctorTuiDensity.standard ||
          layout.density == DoctorTuiDensity.wide
      ? 'Counts  fail $failures${theme.separator}warn $warnings'
            '${theme.separator}manual $manual${theme.separator}pass $passes'
            '${theme.separator}skip $skipped'
      : 'Counts $compactCounts';
  final constrainedCounts =
      layout.density == DoctorTuiDensity.constrained &&
          visibleWidth(countsText) > layout.contentWidth &&
          visibleWidth(compactCounts) <= layout.contentWidth
      ? compactCounts
      : countsText;
  final lines = visibleWidth(constrainedCounts) <= layout.contentWidth
      ? [constrainedCounts]
      : wrapText(constrainedCounts, layout.contentWidth);
  return [for (final line in lines) theme.muted(line)];
}

String _compactCounts(List<CheckResult> results) {
  final counts = _statusCounts(results);
  return 'F${counts.$1} W${counts.$2} M${counts.$3} '
      'P${counts.$4} S${counts.$5}';
}

(int, int, int, int, int) _statusCounts(List<CheckResult> results) {
  var failures = 0;
  var warnings = 0;
  var manual = 0;
  var passes = 0;
  var skipped = 0;
  for (final result in results) {
    switch (result.status) {
      case CheckStatus.fail:
        failures++;
      case CheckStatus.warning:
        warnings++;
      case CheckStatus.manual:
        manual++;
      case CheckStatus.pass:
        passes++;
      case CheckStatus.skipped:
        skipped++;
    }
  }

  return (failures, warnings, manual, passes, skipped);
}

List<String> _labeledLines(
  String label,
  String value,
  int width,
  DoctorTuiTheme theme,
) {
  final prefix = '$label: ';
  final wrapped = wrapText(value, width - prefix.length);
  if (wrapped.isEmpty) return const [];
  return [
    theme.muted('$prefix${wrapped.first}'),
    for (final line in wrapped.skip(1)) theme.muted('  $line'),
  ];
}

String _shortPercent(double value) => value == value.roundToDouble()
    ? value.toStringAsFixed(0)
    : value.toStringAsFixed(1);
