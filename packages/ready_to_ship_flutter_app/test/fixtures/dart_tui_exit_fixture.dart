import 'dart:io';

import 'package:ready_to_ship_core/ready_to_ship_core.dart';
import 'package:ready_to_ship_flutter_app/src/presentation/tui/dart_tui_app.dart';
import 'package:ready_to_ship_flutter_app/src/presentation/tui/doctor_tui_state.dart';
import 'package:ready_to_ship_plugin_sdk/ready_to_ship_plugin_sdk.dart';

Future<void> main() async {
  exitCode =
      await DartTuiDoctorApp(
        request: const DoctorRunRequest(projectRoot: '/tmp'),
        useColor: false,
      ).run(
        _ImmediateRun(),
        const DoctorTuiState(
          session: DoctorSession(running: true),
          phase: DoctorTuiPhase.running,
        ),
      );
}

final class _ImmediateRun implements DoctorRun {
  @override
  Future<void> cancel() async {}

  @override
  Stream<DoctorRunEvent> execute(DoctorRunRequest request) async* {
    yield const DoctorRunStarted([]);
    yield const DoctorRunCompleted(
      DoctorReport(
        score: 100,
        threshold: 90,
        ready: true,
        hasCriticalFailure: false,
        categoryScores: {},
        results: [],
      ),
    );
  }
}
