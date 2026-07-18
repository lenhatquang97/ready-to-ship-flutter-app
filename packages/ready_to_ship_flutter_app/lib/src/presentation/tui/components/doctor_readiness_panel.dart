import 'package:ready_to_ship_plugin_sdk/ready_to_ship_plugin_sdk.dart';

import '../doctor_tui_layout.dart';
import '../doctor_tui_state.dart';
import '../doctor_tui_text.dart';
import '../doctor_tui_theme.dart';

List<String> renderDoctorReadiness(
  DoctorTuiState state,
  DoctorTuiLayout layout,
  DoctorTuiTheme theme,
) {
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
      lines[1] =
          '${theme.danger('critical blocker')}'
          '${theme.separator}${theme.muted(compactCounts)}';
    } else {
      lines.add(_countsLine(state.session.results, layout, theme));
    }
  }
  return lines;
}

List<String> _runningLines(
  DoctorTuiState state,
  DoctorTuiLayout layout,
  DoctorTuiTheme theme,
) {
  final progress = state.progress;
  final active = progress.activePluginIds.toList()..sort();
  final activeLabel = active.isEmpty ? 'none' : active.join(', ');
  final fraction = '${progress.finished}/${progress.total} plugins';
  final checking = 'checking${theme.ellipsis}';

  if (layout.density == DoctorTuiDensity.constrained) {
    return [
      theme.accent('CHECKING${theme.separator}$fraction'),
      'Active: $activeLabel${theme.separator}$checking',
      _countsLine(state.session.results, layout, theme),
    ];
  }
  return [
    theme.accent('CHECKING  $fraction'),
    'Active: $activeLabel${theme.separator}$checking',
    _countsLine(state.session.results, layout, theme),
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
    status(
      '$verdict${theme.separator}Score ${_shortPercent(report.score)}%'
      '${theme.separator}Target ${_shortPercent(report.threshold)}%',
    ),
  ];
  if (report.hasCriticalFailure) lines.add(theme.danger('critical blocker'));
  return lines;
}

String _countsLine(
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

  if (layout.density == DoctorTuiDensity.standard ||
      layout.density == DoctorTuiDensity.wide) {
    return theme.muted(
      'Counts  fail $failures${theme.separator}warn $warnings'
      '${theme.separator}manual $manual${theme.separator}pass $passes'
      '${theme.separator}skip $skipped',
    );
  }
  return theme.muted('Counts ${_compactCounts(results)}');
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
