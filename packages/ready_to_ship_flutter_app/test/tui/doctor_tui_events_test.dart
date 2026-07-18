import 'dart:async';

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

  test(
    'stream emits policy activity only after deterministic completion',
    () async {
      final gate = Completer<void>();
      final independentStarted = Completer<void>();
      CheckRequest? policyRequest;
      final run = StreamingDoctorRun(
        config: ProjectConfig(
          networkAllowed: true,
          plugins: const [
            PluginConfig(id: 'android', command: ['android']),
            PluginConfig(id: 'policy_intelligence', command: ['policy']),
          ],
        ),
        clients: {
          'android': _EventPluginClient(
            manifest: _eventManifest(
              id: 'android',
              checkId: 'android.application_id',
            ),
            check: (request) async {
              independentStarted.complete();
              await gate.future;
              return const [
                CheckResult(
                  checkId: 'android.application_id',
                  status: CheckStatus.pass,
                  summary: 'Application ID set',
                  metadata: {'applicationId': 'dev.ready.app'},
                ),
              ];
            },
          ),
          'policy_intelligence': _EventPluginClient(
            manifest: _eventManifest(
              id: 'policy_intelligence',
              checkId: 'policy.store_updates',
              requiresNetwork: true,
            ),
            check: (request) async {
              policyRequest = request;
              return const [
                CheckResult(
                  checkId: 'policy.store_updates',
                  status: CheckStatus.pass,
                  summary: 'Policy current',
                ),
              ];
            },
          ),
        },
      );

      final eventsFuture = run
          .execute(const DoctorRunRequest(projectRoot: '/tmp/app'))
          .toList();
      await independentStarted.future;
      gate.complete();
      final events = await eventsFuture;
      final activity = <String>[
        for (final event in events)
          if (event is PluginRunStarted)
            '${event.pluginId}:start'
          else if (event is PluginRunCompleted)
            '${event.pluginId}:done',
      ];

      expect(activity, [
        'android:start',
        'android:done',
        'policy_intelligence:start',
        'policy_intelligence:done',
      ]);
      expect(
        (policyRequest!.configuration['appSnapshot'] as Map)['applicationId'],
        'dev.ready.app',
      );
    },
  );
}

PluginManifest _eventManifest({
  required String id,
  required String checkId,
  bool requiresNetwork = false,
}) => PluginManifest(
  id: id,
  name: id,
  version: '1.0.0',
  protocolVersion: protocolVersion,
  supportedPlatforms: const {'android'},
  requiresNetwork: requiresNetwork,
  checks: [
    CheckDefinition(
      id: checkId,
      title: checkId,
      category: 'test',
      defaultWeight: 1,
    ),
  ],
);

typedef _EventCheck = Future<List<CheckResult>> Function(CheckRequest request);

final class _EventPluginClient implements PluginClient {
  _EventPluginClient({required this.manifest, required _EventCheck check})
    : _check = check;

  @override
  final PluginManifest manifest;
  final _EventCheck _check;

  @override
  Future<List<CheckResult>> check(CheckRequest request) => _check(request);
}
