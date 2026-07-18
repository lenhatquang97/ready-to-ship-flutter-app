import 'dart:async';
import 'dart:io';

import 'package:dart_tui/dart_tui.dart';
import 'package:ready_to_ship_core/ready_to_ship_core.dart';
import 'package:ready_to_ship_plugin_sdk/ready_to_ship_plugin_sdk.dart';

import '../../infrastructure/terminal_runtime.dart';
import 'doctor_keymap.dart';
import 'doctor_tui_reducer.dart';
import 'doctor_tui_state.dart';
import 'doctor_tui_theme.dart';
import 'doctor_tui_view.dart';

final class DoctorRunEventMsg extends Msg {
  const DoctorRunEventMsg(this.event);
  final DoctorRunEvent event;
}

final class DoctorRunErrorMsg extends Msg {
  const DoctorRunErrorMsg(this.message);
  final String message;
}

final class DoctorTuiTeaModel extends OutcomeModel<int> {
  DoctorTuiTeaModel({
    required this.state,
    required this.theme,
    required this.onRerun,
    required this.onCancel,
    this.startOnInit = false,
    this.outcome,
  });

  final DoctorTuiState state;
  final DoctorTuiTheme theme;
  final Future<void> Function() onRerun;
  final Future<void> Function() onCancel;
  final bool startOnInit;

  @override
  final int? outcome;

  @override
  Cmd? init() => startOnInit ? _effect(onRerun) : null;

  @override
  (Model, Cmd?) update(Msg msg) {
    if (msg case WindowSizeMsg(:final width, :final height)) {
      return (
        _next(reduceDoctorTui(state, ResizeTuiAction(width, height))),
        null,
      );
    }
    if (msg case DoctorRunEventMsg(:final event)) {
      return (_next(_applyEvent(state, event)), null);
    }
    if (msg case DoctorRunErrorMsg(:final message)) {
      return (
        _next(
          state.copyWith(
            phase: DoctorTuiPhase.error,
            session: state.session.reduce(
              ReplaceResultsIntent(state.session.results),
            ),
            notice: 'Doctor execution failed: $message',
          ),
        ),
        null,
      );
    }
    if (msg is! KeyMsg) return (this, null);

    if (msg.key == 'ctrl+c') {
      return (_next(state, outcome: 130), _effect(onCancel));
    }
    final action = mapDoctorKey(_normalizeKey(msg.key), state);
    final nextState = reduceDoctorTui(state, action);
    if (action is CopyTuiAction) {
      return (
        _next(nextState.copyWith(notice: 'Finding copied to clipboard.')),
        setClipboard(_selectedFindingText(state)),
      );
    }
    if (action is RerunTuiAction) {
      return (_next(nextState), _effect(onRerun));
    }
    if (action is ConfirmCancellationTuiAction) {
      return (_next(nextState, outcome: 130), _effect(onCancel));
    }
    if (nextState.quitRequested) {
      return (_next(nextState, outcome: _exitCode(state.report)), null);
    }
    return (_next(nextState), null);
  }

  DoctorTuiTeaModel _next(DoctorTuiState nextState, {int? outcome}) =>
      DoctorTuiTeaModel(
        state: nextState,
        theme: theme,
        onRerun: onRerun,
        onCancel: onCancel,
        outcome: outcome,
      );

  @override
  View view() => View(
    content: renderDoctorFrame(state, theme),
    altScreen: true,
    windowTitle: 'Ready to Ship · Flutter Doctor',
  );
}

final class DartTuiDoctorApp {
  DartTuiDoctorApp({
    required this.request,
    this.useColor = true,
    TerminalRuntime? terminalRuntime,
  }) : _terminalRuntime = terminalRuntime ?? TerminalRuntime();

  final DoctorRunRequest request;
  final bool useColor;
  final TerminalRuntime _terminalRuntime;

  Future<int> run(DoctorRun run, DoctorTuiState initialState) async {
    StreamSubscription<DoctorRunEvent>? subscription;
    late final Program program;

    Future<void> startRun() async {
      await subscription?.cancel();
      subscription = run
          .execute(request)
          .listen(
            (event) => program.send(DoctorRunEventMsg(event)),
            onError: (Object error) =>
                program.send(DoctorRunErrorMsg('$error')),
          );
    }

    final model = DoctorTuiTeaModel(
      state: initialState,
      theme: DoctorTuiTheme(useColor: useColor),
      onRerun: startRun,
      onCancel: run.cancel,
      startOnInit: true,
    );
    program = Program(
      options: const ProgramOptions(altScreen: true, hideCursor: true),
      programOptions: [
        // Bypass dart_tui's cached broadcast stdin stream. A cached broadcast
        // keeps the Dart event loop alive after the last UI subscription ends.
        withInput(stdin),
        withColorProfile(
          useColor ? ColorProfile.ansi256 : ColorProfile.noColor,
        ),
      ],
    );

    return _terminalRuntime.runGuarded(() async {
      try {
        return await program.runForResult<int>(model) ?? 2;
      } finally {
        await subscription?.cancel();
      }
    });
  }
}

DoctorTuiState _applyEvent(DoctorTuiState state, DoctorRunEvent event) =>
    switch (event) {
      DoctorRunStarted() => state.copyWith(
        phase: DoctorTuiPhase.running,
        clearReport: true,
        clearNotice: true,
        session: state.session.reduce(const BeginRerunIntent()),
      ),
      PluginRunStarted(:final pluginId) => state.copyWith(
        notice: 'Checking $pluginId…',
      ),
      PluginRunCompleted(:final pluginId, :final results) => state.copyWith(
        notice: 'Completed $pluginId.',
        session: state.session.reduce(
          ReplaceResultsIntent([
            ...state.session.results,
            ...results,
          ], running: true),
        ),
      ),
      PluginRunFailed(:final pluginId, :final diagnostic) => state.copyWith(
        notice: '$pluginId failed: $diagnostic',
      ),
      DoctorRunCompleted(:final report) => state.copyWith(
        phase: DoctorTuiPhase.complete,
        report: report,
        notice: report.ready ? 'Ready to ship.' : 'Review the findings below.',
        session: state.session.reduce(ReplaceResultsIntent(report.results)),
      ),
      DoctorRunCancelled() => state.copyWith(
        phase: DoctorTuiPhase.complete,
        notice: 'Doctor run cancelled.',
        session: state.session.reduce(
          ReplaceResultsIntent(state.session.results),
        ),
      ),
    };

Cmd _effect(Future<void> Function() effect) => () async {
  await effect();
  return null;
};

String _normalizeKey(String key) => key == 'esc' ? 'escape' : key;

String _selectedFindingText(DoctorTuiState state) {
  final finding = state.session.selectedFinding;
  if (finding == null) return 'No finding selected.';
  return [
    '${finding.checkId}: ${finding.summary}',
    ...finding.evidence,
    if (finding.remediation != null) 'Fix: ${finding.remediation}',
  ].join('\n');
}

int _exitCode(DoctorReport? report) {
  if (report == null || report.diagnostics.isNotEmpty) return 2;
  return report.ready ? 0 : 1;
}
