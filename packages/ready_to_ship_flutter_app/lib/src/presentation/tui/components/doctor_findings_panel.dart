import 'package:ready_to_ship_plugin_sdk/ready_to_ship_plugin_sdk.dart';

import '../doctor_tui_layout.dart';
import '../doctor_tui_state.dart';
import '../doctor_tui_text.dart';
import '../doctor_tui_theme.dart';

final class DoctorFindingsBlock {
  const DoctorFindingsBlock({required this.lines, required this.selectedLine});

  final List<String> lines;
  final int selectedLine;
}

DoctorFindingsBlock renderDoctorFindings(
  DoctorTuiState state,
  DoctorTuiLayout layout,
  DoctorTuiTheme theme,
) {
  final findings = state.session.visibleFindings;
  final query = state.session.query.trim().isEmpty
      ? ''
      : '${theme.separator}${theme.quote(state.session.query)}';
  final lines = <String>[
    theme.strong(
      'FINDINGS ${findings.length}/${state.session.results.length}'
      '${theme.separator}${state.session.filter.name}$query',
    ),
  ];
  var selectedLine = 0;

  if (findings.isEmpty) {
    lines.add(
      theme.muted(
        state.phase == DoctorTuiPhase.running
            ? '  Waiting for findings${theme.ellipsis}'
            : '  No findings match this view.',
      ),
    );
    return DoctorFindingsBlock(lines: lines, selectedLine: selectedLine);
  }

  final width = layout.contentWidth;
  for (var index = 0; index < findings.length; index++) {
    final finding = findings[index];
    final selected = index == state.session.selectedIndex;
    if (selected) selectedLine = lines.length;
    lines.add(_findingHeader(finding, selected, width, theme));
    lines.addAll(_summaryLines(finding.summary, width));
    if (state.session.expandedCheckIds.contains(finding.checkId)) {
      lines.addAll(_detailLines(finding, width, theme));
    }
  }

  return DoctorFindingsBlock(lines: lines, selectedLine: selectedLine);
}

String _findingHeader(
  CheckResult finding,
  bool selected,
  int width,
  DoctorTuiTheme theme,
) {
  final marker = selected ? theme.accent(theme.selected) : ' ';
  final glyph = switch (finding.status) {
    CheckStatus.fail => theme.danger(theme.failure),
    CheckStatus.warning => theme.accent(theme.warning),
    CheckStatus.manual => theme.accent(theme.manual),
    CheckStatus.pass => theme.success(theme.passed),
    CheckStatus.skipped => theme.muted(theme.skipped),
  };
  final id = clipVisible(finding.checkId, width - 4, ellipsis: theme.ellipsis);
  final styledId = selected ? theme.accent(id) : id;
  return '$marker $glyph $styledId';
}

List<String> _summaryLines(String summary, int width) => [
  for (final line in wrapText(summary, width - 4)) '    $line',
];

List<String> _detailLines(
  CheckResult finding,
  int width,
  DoctorTuiTheme theme,
) {
  final lines = <String>[];
  final plugin =
      _metadataString(finding, 'plugin') ??
      _metadataString(finding, 'pluginId');
  if (plugin != null) {
    lines.addAll(_labeledDetail('Plugin', plugin, width, theme));
  }
  for (final evidence in finding.evidence) {
    lines.addAll(_labeledDetail('Evidence', evidence, width, theme));
  }
  final impact = _metadataString(finding, 'impact');
  if (impact != null) {
    lines.addAll(_labeledDetail('Impact', impact, width, theme));
  }
  if (finding.remediation case final remediation?) {
    if (remediation.trim().isNotEmpty) {
      lines.addAll(_labeledDetail('Fix', remediation, width, theme));
    }
  }
  if (finding.durationMilliseconds > 0) {
    lines.addAll(
      _labeledDetail(
        'Duration',
        '${finding.durationMilliseconds} ms',
        width,
        theme,
      ),
    );
  }
  return lines;
}

List<String> _labeledDetail(
  String label,
  String value,
  int width,
  DoctorTuiTheme theme,
) {
  final prefix = '    $label: ';
  final continuation = '      ';
  final wrapped = wrapText(value, width - prefix.length);
  if (wrapped.isEmpty) return const [];
  return [
    theme.muted('$prefix${wrapped.first}'),
    for (final line in wrapped.skip(1)) theme.muted('$continuation$line'),
  ];
}

String? _metadataString(CheckResult finding, String key) {
  final value = finding.metadata[key];
  return value is String && value.trim().isNotEmpty ? value : null;
}
