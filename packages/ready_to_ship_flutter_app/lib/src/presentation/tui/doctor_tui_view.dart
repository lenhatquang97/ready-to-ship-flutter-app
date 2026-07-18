import 'dart:math' as math;

import 'components/doctor_findings_panel.dart';
import 'components/doctor_header_panel.dart';
import 'components/doctor_readiness_panel.dart';
import 'components/doctor_shortcut_bar.dart';
import 'doctor_tui_layout.dart';
import 'doctor_tui_state.dart';
import 'doctor_tui_text.dart';
import 'doctor_tui_theme.dart';

String renderDoctorFrame(DoctorTuiState state, DoctorTuiTheme theme) {
  final layout = DoctorTuiLayout.fromViewport(state.width, state.height);
  final header = renderDoctorHeader(state, layout, theme);
  final readiness = renderDoctorReadiness(state, layout, theme);
  final findings = renderDoctorFindings(state, layout, theme);
  final footer = renderDoctorShortcutBar(state, layout, theme);
  final height = math.max(0, state.height);

  final topCapacity = math.max(0, height - footer.length);
  final top = [...header, ...readiness].take(topCapacity).toList();
  final bodyHeight = math.max(0, height - top.length - footer.length);
  final body = _visibleFindings(findings, bodyHeight);
  final lines = [...top, ...body, ...footer];
  final width = math.max(0, state.width);

  return lines
      .take(height)
      .map((line) => _clipAtBoundary(line, width, theme))
      .join('\n');
}

List<String> _visibleFindings(DoctorFindingsBlock findings, int bodyHeight) {
  if (bodyHeight == 0) return const [];
  final maxStart = math.max(0, findings.lines.length - bodyHeight);
  final start = (findings.selectedLine - bodyHeight + 1).clamp(0, maxStart);
  final visible = findings.lines.skip(start).take(bodyHeight).toList();
  while (visible.length < bodyHeight) {
    visible.add('');
  }
  return visible;
}

String _clipAtBoundary(String value, int width, DoctorTuiTheme theme) =>
    visibleWidth(value) <= width
    ? value
    : clipVisible(value, width, ellipsis: theme.ellipsis);
