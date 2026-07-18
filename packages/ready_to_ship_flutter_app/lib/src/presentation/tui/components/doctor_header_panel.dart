import '../doctor_tui_layout.dart';
import '../doctor_tui_state.dart';
import '../doctor_tui_theme.dart';

List<String> renderDoctorHeader(
  DoctorTuiState state,
  DoctorTuiLayout layout,
  DoctorTuiTheme theme,
) {
  final title = switch (layout.density) {
    DoctorTuiDensity.standard || DoctorTuiDensity.wide =>
      '${theme.sparkle} Ready to Ship${theme.separator}Flutter Doctor',
    DoctorTuiDensity.compact ||
    DoctorTuiDensity.constrained => '${theme.sparkle} Ready to Ship',
  };

  if (layout.density == DoctorTuiDensity.constrained) {
    return [theme.accent(title)];
  }

  final horizontal = theme.useGlyphs ? '─' : '-';
  final topLeft = theme.useGlyphs ? '╭' : '+';
  final topRight = theme.useGlyphs ? '╮' : '+';
  final bottomLeft = theme.useGlyphs ? '╰' : '+';
  final bottomRight = theme.useGlyphs ? '╯' : '+';
  final vertical = theme.useGlyphs ? '│' : '|';
  final border = horizontal * (title.length + 2);

  return [
    theme.accent('$topLeft$border$topRight'),
    theme.accent('$vertical $title $vertical'),
    theme.accent('$bottomLeft$border$bottomRight'),
  ];
}
