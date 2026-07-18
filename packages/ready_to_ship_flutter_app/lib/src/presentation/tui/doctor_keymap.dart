import 'doctor_tui_reducer.dart';
import 'doctor_tui_state.dart';

DoctorTuiAction mapDoctorKey(String key, DoctorTuiState state) {
  if (state.searching) {
    return switch (key) {
      'enter' => const SubmitSearchTuiAction(),
      'escape' => const CancelSearchTuiAction(),
      'backspace' => const BackspaceSearchTuiAction(),
      _ when key.length == 1 => AppendSearchTuiAction(key),
      _ => const NoopTuiAction(),
    };
  }

  if (state.showCancelConfirmation) {
    return switch (key.toLowerCase()) {
      'y' || 'enter' => const ConfirmCancellationTuiAction(),
      'n' || 'escape' || 'q' => const DismissCancellationTuiAction(),
      _ => const NoopTuiAction(),
    };
  }

  return switch (key) {
    'up' || 'k' => const MoveTuiAction(-1),
    'down' || 'j' => const MoveTuiAction(1),
    'right' => const SetExpansionTuiAction(true),
    'left' => const SetExpansionTuiAction(false),
    'enter' || 'space' => const ToggleTuiAction(),
    'f' => const CycleFilterTuiAction(),
    '/' => const BeginSearchTuiAction(),
    'y' => const CopyTuiAction(),
    'r' => const RerunTuiAction(),
    '?' => const ToggleHelpTuiAction(),
    'q' || 'escape' => const QuitTuiAction(),
    _ => const NoopTuiAction(),
  };
}
