import 'package:ready_to_ship_core/ready_to_ship_core.dart';
import 'package:ready_to_ship_plugin_sdk/ready_to_ship_plugin_sdk.dart';

import 'doctor_tui_progress.dart';

enum DoctorTuiPhase { idle, running, complete, cancelled, error }

final class DoctorTuiState {
  DoctorTuiState({
    required this.session,
    this.report,
    DoctorTuiProgress? progress,
    List<String> executionDiagnostics = const [],
    this.width = 80,
    this.height = 24,
    this.phase = DoctorTuiPhase.complete,
    this.searching = false,
    this.searchBuffer = '',
    this.showHelp = false,
    this.showCancelConfirmation = false,
    this.notice,
    this.copyRequested = false,
    this.rerunRequested = false,
    this.quitRequested = false,
    this.cancelRequested = false,
  }) : progress = progress ?? DoctorTuiProgress(),
       executionDiagnostics = List.unmodifiable(executionDiagnostics);

  final DoctorSession session;
  final DoctorReport? report;
  final DoctorTuiProgress progress;
  final List<String> executionDiagnostics;
  final int width;
  final int height;
  final DoctorTuiPhase phase;
  final bool searching;
  final String searchBuffer;
  final bool showHelp;
  final bool showCancelConfirmation;
  final String? notice;
  final bool copyRequested;
  final bool rerunRequested;
  final bool quitRequested;
  final bool cancelRequested;

  DoctorTuiState copyWith({
    DoctorSession? session,
    DoctorReport? report,
    bool clearReport = false,
    DoctorTuiProgress? progress,
    bool clearProgress = false,
    List<String>? executionDiagnostics,
    bool clearExecutionDiagnostics = false,
    int? width,
    int? height,
    DoctorTuiPhase? phase,
    bool? searching,
    String? searchBuffer,
    bool? showHelp,
    bool? showCancelConfirmation,
    String? notice,
    bool clearNotice = false,
    bool? copyRequested,
    bool? rerunRequested,
    bool? quitRequested,
    bool? cancelRequested,
  }) => DoctorTuiState(
    session: session ?? this.session,
    report: clearReport ? null : report ?? this.report,
    progress: clearProgress ? DoctorTuiProgress() : progress ?? this.progress,
    executionDiagnostics: clearExecutionDiagnostics
        ? const []
        : executionDiagnostics ?? this.executionDiagnostics,
    width: width ?? this.width,
    height: height ?? this.height,
    phase: phase ?? this.phase,
    searching: searching ?? this.searching,
    searchBuffer: searchBuffer ?? this.searchBuffer,
    showHelp: showHelp ?? this.showHelp,
    showCancelConfirmation:
        showCancelConfirmation ?? this.showCancelConfirmation,
    notice: clearNotice ? null : notice ?? this.notice,
    copyRequested: copyRequested ?? this.copyRequested,
    rerunRequested: rerunRequested ?? this.rerunRequested,
    quitRequested: quitRequested ?? this.quitRequested,
    cancelRequested: cancelRequested ?? this.cancelRequested,
  );
}
