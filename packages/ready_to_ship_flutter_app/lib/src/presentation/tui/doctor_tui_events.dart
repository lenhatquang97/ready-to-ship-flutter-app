import 'package:ready_to_ship_core/ready_to_ship_core.dart';

import 'doctor_tui_state.dart';

DoctorTuiState applyDoctorRunEvent(
  DoctorTuiState state,
  DoctorRunEvent event,
) => switch (event) {
  DoctorRunStarted(:final pluginIds) => state.copyWith(
    phase: DoctorTuiPhase.running,
    clearReport: true,
    clearNotice: true,
    clearExecutionDiagnostics: true,
    progress: state.progress.start(pluginIds),
    session: state.session.reduce(const BeginRerunIntent()),
  ),
  PluginRunStarted(:final pluginId) => state.copyWith(
    progress: state.progress.markStarted(pluginId),
    notice: 'Checking $pluginId…',
  ),
  PluginRunCompleted(:final pluginId, :final results) => state.copyWith(
    progress: state.progress.markCompleted(pluginId),
    notice: 'Completed $pluginId.',
    session: state.session.reduce(
      ReplaceResultsIntent([
        ...state.session.results,
        ...results,
      ], running: true),
    ),
  ),
  PluginRunFailed(:final pluginId, :final diagnostic) => state.copyWith(
    progress: state.progress.markFailed(pluginId),
    executionDiagnostics: [
      ...state.executionDiagnostics,
      '$pluginId: $diagnostic',
    ],
    notice: '$pluginId could not complete.',
  ),
  DoctorRunCompleted(:final report) => state.copyWith(
    phase: DoctorTuiPhase.complete,
    report: report,
    executionDiagnostics: report.diagnostics,
    session: state.session.reduce(ReplaceResultsIntent(report.results)),
  ),
  DoctorRunCancelled() => state.copyWith(
    phase: DoctorTuiPhase.cancelled,
    clearReport: true,
    session: state.session.reduce(ReplaceResultsIntent(state.session.results)),
  ),
};

DoctorTuiState applyDoctorRunError(DoctorTuiState state, String error) =>
    state.copyWith(
      phase: DoctorTuiPhase.error,
      clearReport: true,
      executionDiagnostics: [...state.executionDiagnostics, error],
      session: state.session.reduce(
        ReplaceResultsIntent(state.session.results),
      ),
    );
