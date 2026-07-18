import '../doctor_tui_layout.dart';
import '../doctor_tui_state.dart';
import '../doctor_tui_text.dart';
import '../doctor_tui_theme.dart';

List<String> renderDoctorShortcutBar(
  DoctorTuiState state,
  DoctorTuiLayout layout,
  DoctorTuiTheme theme,
) {
  final lines = <String>[theme.muted(theme.horizontal * layout.contentWidth)];

  if (state.showHelp) {
    lines.add(theme.accent('HELP'));
    lines.add(
      'j/k move${theme.separator}enter inspect'
      '${theme.separator}f filter${theme.separator}/ search',
    );
  } else if (state.showCancelConfirmation) {
    lines.add(theme.danger('Cancel the active doctor run? [y/N]'));
  } else if (state.searching) {
    lines.add(theme.accent('/ ${state.searchBuffer}_'));
  } else if (state.notice case final notice?) {
    lines.add(theme.muted(sanitizeTerminalText(notice)));
  }

  switch (layout.density) {
    case DoctorTuiDensity.standard:
    case DoctorTuiDensity.wide:
      lines.addAll([
        '${theme.navigationKeys} move${theme.separator}enter inspect'
            '${theme.separator}f filter${theme.separator}/ search',
        'y copy${theme.separator}r rerun${theme.separator}? help'
            '${theme.separator}q quit',
      ]);
    case DoctorTuiDensity.compact:
      final shortcuts =
          'jk move${theme.separator}enter inspect${theme.separator}? help'
          '${theme.separator}q quit';
      if (shortcuts.length <= layout.contentWidth) {
        lines.add(shortcuts);
      } else {
        lines.addAll([
          'jk move${theme.separator}enter inspect',
          '? help${theme.separator}q quit',
        ]);
      }
    case DoctorTuiDensity.constrained:
      lines.add(
        'jk${theme.separator}enter${theme.separator}?${theme.separator}q',
      );
  }
  return lines;
}
