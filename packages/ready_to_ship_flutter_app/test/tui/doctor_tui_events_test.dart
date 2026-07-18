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

  test(
    'progress snapshots constructor collections and exposes read-only views',
    () {
      final pluginIds = ['flutter_core'];
      final activePluginIds = {'flutter_core'};
      final completedPluginIds = {'android_release'};
      final failedPluginIds = {'policy_intelligence'};
      final progress = DoctorTuiProgress(
        pluginIds: pluginIds,
        activePluginIds: activePluginIds,
        completedPluginIds: completedPluginIds,
        failedPluginIds: failedPluginIds,
      );

      pluginIds.add('web_release');
      activePluginIds.add('web_release');
      completedPluginIds.add('web_release');
      failedPluginIds.add('web_release');

      expect(progress.pluginIds, ['flutter_core']);
      expect(progress.activePluginIds, {'flutter_core'});
      expect(progress.completedPluginIds, {'android_release'});
      expect(progress.failedPluginIds, {'policy_intelligence'});
      expect(
        () => progress.pluginIds.add('web_release'),
        throwsUnsupportedError,
      );
      expect(
        () => progress.activePluginIds.add('web_release'),
        throwsUnsupportedError,
      );
      expect(
        () => progress.completedPluginIds.add('web_release'),
        throwsUnsupportedError,
      );
      expect(
        () => progress.failedPluginIds.add('web_release'),
        throwsUnsupportedError,
      );
    },
  );

  test('state snapshots diagnostics in construction and copy transitions', () {
    final diagnostics = ['first diagnostic'];
    final state = DoctorTuiState(
      session: const DoctorSession(),
      executionDiagnostics: diagnostics,
    );
    final copiedDiagnostics = ['copied diagnostic'];
    final copied = state.copyWith(executionDiagnostics: copiedDiagnostics);

    diagnostics.add('external mutation');
    copiedDiagnostics.add('external mutation');

    expect(state.executionDiagnostics, ['first diagnostic']);
    expect(copied.executionDiagnostics, ['copied diagnostic']);
    expect(
      () => state.executionDiagnostics.add('external mutation'),
      throwsUnsupportedError,
    );
    expect(
      () => copied.executionDiagnostics.add('external mutation'),
      throwsUnsupportedError,
    );
  });

  test('tracks plugin progress without inventing a running report', () {
    var state = DoctorTuiState(session: const DoctorSession());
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
    var state = DoctorTuiState(session: const DoctorSession());
    state = applyDoctorRunEvent(
      state,
      const DoctorRunStarted(['policy_intelligence']),
    );
    state = applyDoctorRunEvent(
      state,
      const PluginRunFailed('policy_intelligence', 'API unavailable'),
    );

    expect(state.progress.failedPluginIds, {'policy_intelligence'});
    expect(state.executionDiagnostics, [
      'policy_intelligence: API unavailable',
    ]);
    expect(state.session.results, isEmpty);
  });

  test('cancellation and stream errors have no trustworthy report', () {
    final cancelled = applyDoctorRunEvent(
      DoctorTuiState(session: const DoctorSession(running: true)),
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
      DoctorTuiState(session: const DoctorSession(running: true)),
      const DoctorRunCompleted(report),
    );

    expect(state.phase, DoctorTuiPhase.complete);
    expect(state.report, same(report));
    expect(state.session.running, isFalse);
  });

  test('no-color rendering strips SGR from plugin activity and notice', () {
    const hostilePluginId =
        'policy_\x1B[8mhidden\x1B[0m_\x1B[31mintelligence\x1B[0m';
    var state = DoctorTuiState(
      session: const DoctorSession(),
      width: 80,
      height: 16,
    );
    state = applyDoctorRunEvent(
      state,
      const DoctorRunStarted([hostilePluginId]),
    );
    state = applyDoctorRunEvent(state, const PluginRunStarted(hostilePluginId));

    final frame = renderDoctorFrame(
      state,
      const DoctorTuiTheme(useColor: false),
    );

    expect(frame, isNot(contains('\x1B[')));
    expect(frame, contains('Active: policy_hidden_intelligence'));
    expect(frame, contains('Checking policy_hidden_intelligence…'));
  });
}
