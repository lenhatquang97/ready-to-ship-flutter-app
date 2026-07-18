import 'package:ready_to_ship_core/ready_to_ship_core.dart';
import 'package:ready_to_ship_flutter_app/ready_to_ship_flutter_app.dart';
import 'package:ready_to_ship_plugin_sdk/ready_to_ship_plugin_sdk.dart';
import 'package:test/test.dart';

void main() {
  const finding = CheckResult(
    checkId: 'android.signing',
    status: CheckStatus.fail,
    summary: 'Debug signing',
  );
  const report = DoctorReport(
    score: 50,
    threshold: 90,
    ready: false,
    hasCriticalFailure: true,
    categoryScores: {},
    results: [finding],
  );

  test('tracks plugin progress without inventing a running report', () {
    var state = const DoctorTuiState(session: DoctorSession());
    state = applyDoctorRunEvent(
      state,
      const DoctorRunStarted(['flutter_core', 'android_release']),
    );
    state = applyDoctorRunEvent(state, const PluginRunStarted('flutter_core'));
    state = applyDoctorRunEvent(
      state,
      const PluginRunCompleted('flutter_core', [finding]),
    );

    expect(state.phase, DoctorTuiPhase.running);
    expect(state.progress.total, 2);
    expect(state.progress.finished, 1);
    expect(state.report, isNull);
    expect(state.session.results, [finding]);
  });

  test('keeps plugin diagnostics separate from findings', () {
    var state = const DoctorTuiState(session: DoctorSession());
    state = applyDoctorRunEvent(state, const DoctorRunStarted(['ios_release']));
    state = applyDoctorRunEvent(
      state,
      const PluginRunFailed('ios_release', 'xcodebuild unavailable'),
    );

    expect(state.progress.failedPluginIds, {'ios_release'});
    expect(state.executionDiagnostics, ['ios_release: xcodebuild unavailable']);
    expect(state.session.results, isEmpty);
  });

  test('cancellation and stream errors have no trustworthy report', () {
    final cancelled = applyDoctorRunEvent(
      const DoctorTuiState(session: DoctorSession(running: true)),
      const DoctorRunCancelled(),
    );
    expect(cancelled.phase, DoctorTuiPhase.cancelled);
    expect(cancelled.report, isNull);

    final failed = applyDoctorRunError(cancelled, 'stream closed');
    expect(failed.phase, DoctorTuiPhase.error);
    expect(failed.executionDiagnostics.last, 'stream closed');
  });

  test('only completion installs the authoritative report', () {
    final state = applyDoctorRunEvent(
      const DoctorTuiState(session: DoctorSession(running: true)),
      const DoctorRunCompleted(report),
    );

    expect(state.phase, DoctorTuiPhase.complete);
    expect(state.report, same(report));
    expect(state.session.running, isFalse);
  });
}
