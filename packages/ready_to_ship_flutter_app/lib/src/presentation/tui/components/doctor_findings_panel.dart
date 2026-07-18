import 'package:ready_to_ship_plugin_sdk/ready_to_ship_plugin_sdk.dart';

import '../doctor_tui_layout.dart';
import '../doctor_tui_state.dart';
import '../doctor_tui_text.dart';
import '../doctor_tui_theme.dart';

final class DoctorFindingsBlock {
  const DoctorFindingsBlock({
    required this.lines,
    required this.selectedStartLine,
    required this.selectedSummaryEndLine,
    this.selectedDetailLine,
  });

  final List<String> lines;
  final int selectedStartLine;
  final int selectedSummaryEndLine;
  final int? selectedDetailLine;

  int get selectedLine => selectedStartLine;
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
  var selectedStartLine = 0;
  var selectedSummaryEndLine = 0;
  int? selectedDetailLine;

  if (findings.isEmpty) {
    lines.add(
      theme.muted(
        state.phase == DoctorTuiPhase.running
            ? '  Waiting for findings${theme.ellipsis}'
            : '  No findings match this view.',
      ),
    );
    return DoctorFindingsBlock(
      lines: lines,
      selectedStartLine: selectedStartLine,
      selectedSummaryEndLine: selectedSummaryEndLine,
    );
  }

  final width = layout.contentWidth;
  for (var index = 0; index < findings.length; index++) {
    final finding = findings[index];
    final selected = index == state.session.selectedIndex;
    if (selected) selectedStartLine = lines.length;
    lines.add(_findingHeader(finding, selected, width, theme));
    final summaries = _summaryLines(finding.summary, width);
    lines.addAll(summaries);
    if (selected) {
      selectedSummaryEndLine = summaries.isEmpty
          ? selectedStartLine
          : selectedStartLine + summaries.length;
    }
    if (state.session.expandedCheckIds.contains(finding.checkId)) {
      final details = _detailLines(finding, width, theme);
      if (selected && details.isNotEmpty) selectedDetailLine = lines.length;
      lines.addAll(details);
    }
  }

  return DoctorFindingsBlock(
    lines: lines,
    selectedStartLine: selectedStartLine,
    selectedSummaryEndLine: selectedSummaryEndLine,
    selectedDetailLine: selectedDetailLine,
  );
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
  final id = clipVisible(
    sanitizeTerminalText(finding.checkId),
    width - 4,
    ellipsis: theme.ellipsis,
  );
  final styledId = selected ? theme.accent(id) : id;
  return '$marker $glyph $styledId';
}

List<String> _summaryLines(String summary, int width) => [
  for (final line in wrapText(sanitizeTerminalText(summary), width - 4))
    '    $line',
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
  for (final entry in finding.metadata.entries) {
    if (_handledMetadataKeys.contains(entry.key)) continue;
    final value = _metadataValue(entry.value);
    if (value == null) continue;
    lines.addAll(
      _labeledDetail(_metadataLabel(entry.key), value, width, theme),
    );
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
  if (value is! String) return null;
  final sanitized = sanitizeTerminalText(value).trim();
  return sanitized.isNotEmpty ? sanitized : null;
}

const _handledMetadataKeys = {'plugin', 'pluginId', 'impact'};

String _metadataLabel(String key) {
  final words = sanitizeTerminalText(key)
      .replaceAllMapped(
        RegExp(r'([a-z0-9])([A-Z])'),
        (match) => '${match.group(1)} ${match.group(2)}',
      )
      .replaceAll(RegExp(r'[_\-.]+'), ' ')
      .trim()
      .split(RegExp(r'\s+'))
      .where((word) => word.isNotEmpty)
      .indexed
      .map((entry) => _metadataLabelWord(entry.$2, first: entry.$1 == 0))
      .toList(growable: false);
  return words.isEmpty ? 'Metadata' : words.join(' ');
}

String _metadataLabelWord(String word, {required bool first}) {
  final normalized = word.toLowerCase();
  if (normalized == 'api') return 'API';
  if (normalized == 'id') return 'ID';
  if (normalized == 'sdk') return 'SDK';
  return first
      ? '${normalized.substring(0, 1).toUpperCase()}${normalized.substring(1)}'
      : normalized;
}

String? _metadataValue(Object? value) {
  if (value == null) return 'unknown';
  if (value is String) {
    final sanitized = sanitizeTerminalText(value).trim();
    return sanitized.isEmpty ? null : sanitized;
  }
  if (value is num || value is bool) return value.toString();
  if (value is Iterable<Object?>) {
    final values = value
        .map(_metadataValue)
        .whereType<String>()
        .where((item) => item.isNotEmpty)
        .toList(growable: false);
    return values.isEmpty ? null : values.join(', ');
  }
  if (value is Map<Object?, Object?>) {
    final values = value.entries
        .map((entry) {
          final key = _metadataValue(entry.key);
          final item = _metadataValue(entry.value);
          return key == null || item == null ? null : '$key=$item';
        })
        .whereType<String>()
        .toList(growable: false);
    return values.isEmpty ? null : values.join(', ');
  }
  final sanitized = sanitizeTerminalText(value.toString()).trim();
  return sanitized.isEmpty ? null : sanitized;
}
