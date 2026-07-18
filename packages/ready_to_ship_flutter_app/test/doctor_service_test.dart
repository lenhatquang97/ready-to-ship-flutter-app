import 'dart:async';

import 'package:ready_to_ship_flutter_app/ready_to_ship_flutter_app.dart';
import 'package:ready_to_ship_plugin_sdk/ready_to_ship_plugin_sdk.dart';
import 'package:test/test.dart';

void main() {
  const definition = CheckDefinition(
    id: 'remote.policy',
    title: 'Remote policy',
    category: 'policy',
    defaultWeight: 2,
  );
  const manifest = PluginManifest(
    id: 'remote',
    name: 'Remote',
    version: '1.0.0',
    protocolVersion: protocolVersion,
    supportedPlatforms: {'android'},
    requiresNetwork: true,
    checks: [definition],
  );

  test('offline mode skips a network plugin without invoking checks', () async {
    final plugin = _FakePluginClient(manifest: manifest);
    final report = await DoctorService().run(
      projectRoot: '/tmp/app',
      config: ProjectConfig(
        plugins: const [
          PluginConfig(id: 'remote', command: ['remote']),
        ],
      ),
      clients: {'remote': plugin},
      offline: true,
    );

    expect(plugin.checked, isFalse);
    expect(report.results.single.status, CheckStatus.skipped);
  });

  test('plugin failure produces an untrustworthy report diagnostic', () async {
    final plugin = _FakePluginClient(
      manifest: manifest,
      error: StateError('crashed with OPENAI_API_KEY=super-secret'),
    );
    final report = await DoctorService().run(
      projectRoot: '/tmp/app',
      config: ProjectConfig(
        networkAllowed: true,
        plugins: const [
          PluginConfig(id: 'remote', command: ['remote']),
        ],
      ),
      clients: {'remote': plugin},
      offline: false,
      secretValues: const ['super-secret'],
    );

    expect(report.ready, isFalse);
    expect(report.diagnostics.single, contains('[REDACTED]'));
    expect(report.diagnostics.single, isNot(contains('super-secret')));
  });

  test(
    'policy intelligence runs after independent checks with an app snapshot',
    () async {
      final log = <String>[];
      final flutterGate = Completer<void>();
      final androidGate = Completer<void>();
      final bothStarted = Completer<void>();
      final flutterDone = Completer<void>();
      var independentStarts = 0;
      CheckRequest? policyRequest;
      void recordStart(String id) {
        log.add('$id:start');
        independentStarts += 1;
        if (independentStarts == 2) bothStarted.complete();
      }

      final reportFuture = DoctorService().run(
        projectRoot: '/tmp/app',
        config: ProjectConfig(
          networkAllowed: true,
          plugins: const [
            PluginConfig(id: 'flutter', command: ['flutter']),
            PluginConfig(id: 'android', command: ['android']),
            PluginConfig(
              id: 'policy_intelligence',
              command: ['policy'],
              configuration: {'model': 'custom-model'},
            ),
          ],
        ),
        clients: {
          'flutter': _CallbackPluginClient(
            manifest: _manifest(id: 'flutter', checkId: 'flutter.version'),
            check: (request) async {
              expect(request.configuration, isNot(contains('appSnapshot')));
              recordStart('flutter');
              await flutterGate.future;
              log.add('flutter:done');
              flutterDone.complete();
              return const [
                CheckResult(
                  checkId: 'flutter.version',
                  status: CheckStatus.pass,
                  summary: 'Versioned',
                  metadata: {'appVersion': '1.0.0+1'},
                ),
              ];
            },
          ),
          'android': _CallbackPluginClient(
            manifest: _manifest(
              id: 'android',
              checkId: 'android.application_id',
            ),
            check: (request) async {
              expect(request.configuration, isNot(contains('appSnapshot')));
              recordStart('android');
              await androidGate.future;
              log.add('android:done');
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
          'policy_intelligence': _CallbackPluginClient(
            manifest: _manifest(
              id: 'policy_intelligence',
              checkId: 'policy.store_updates',
              requiresNetwork: true,
            ),
            check: (request) async {
              policyRequest = request;
              log.add('policy:start');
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
        offline: false,
      );

      await bothStarted.future;
      expect(log, ['flutter:start', 'android:start']);
      flutterGate.complete();
      await flutterDone.future;
      androidGate.complete();
      await reportFuture;

      expect(log, [
        'flutter:start',
        'android:start',
        'flutter:done',
        'android:done',
        'policy:start',
      ]);
      final snapshot = policyRequest!.configuration['appSnapshot'] as Map;
      expect(policyRequest!.configuration['model'], 'custom-model');
      expect(snapshot['applicationId'], 'dev.ready.app');
      expect(snapshot['appVersion'], '1.0.0+1');
    },
  );

  test(
    'offline policy receives the request while other network plugins stay gated',
    () async {
      final remote = _FakePluginClient(manifest: manifest);
      CheckRequest? policyRequest;
      final policy = _CallbackPluginClient(
        manifest: _manifest(
          id: 'policy_intelligence',
          checkId: 'policy.store_updates',
          requiresNetwork: true,
        ),
        check: (request) async {
          policyRequest = request;
          return const [
            CheckResult(
              checkId: 'policy.store_updates',
              status: CheckStatus.skipped,
              summary: 'Policy intelligence is unavailable offline.',
            ),
          ];
        },
      );

      await DoctorService().run(
        projectRoot: '/tmp/app',
        config: ProjectConfig(
          networkAllowed: true,
          plugins: const [
            PluginConfig(id: 'remote', command: ['remote']),
            PluginConfig(id: 'policy_intelligence', command: ['policy']),
          ],
        ),
        clients: {'remote': remote, 'policy_intelligence': policy},
        offline: true,
      );

      expect(remote.checked, isFalse);
      expect(policyRequest, isNotNull);
      expect(policyRequest!.offline, isTrue);
    },
  );

  test(
    'project network policy gates other clients while policy still inspects input',
    () async {
      final remote = _FakePluginClient(manifest: manifest);
      CheckRequest? policyRequest;
      final policy = _CallbackPluginClient(
        manifest: _manifest(
          id: 'policy_intelligence',
          checkId: 'policy.store_updates',
          requiresNetwork: true,
        ),
        check: (request) async {
          policyRequest = request;
          return const [
            CheckResult(
              checkId: 'policy.store_updates',
              status: CheckStatus.warning,
              summary: 'No API key',
            ),
          ];
        },
      );

      await DoctorService().run(
        projectRoot: '/tmp/app',
        config: ProjectConfig(
          networkAllowed: false,
          plugins: const [
            PluginConfig(id: 'remote', command: ['remote']),
            PluginConfig(id: 'policy_intelligence', command: ['policy']),
          ],
        ),
        clients: {'remote': remote, 'policy_intelligence': policy},
        offline: false,
      );

      expect(remote.checked, isFalse);
      expect(policyRequest, isNotNull);
      expect(policyRequest!.offline, isFalse);
    },
  );
}

PluginManifest _manifest({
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

typedef _CheckCallback =
    Future<List<CheckResult>> Function(CheckRequest request);

final class _CallbackPluginClient implements PluginClient {
  _CallbackPluginClient({required this.manifest, required _CheckCallback check})
    : _check = check;

  @override
  final PluginManifest manifest;
  final _CheckCallback _check;

  @override
  Future<List<CheckResult>> check(CheckRequest request) => _check(request);
}

final class _FakePluginClient implements PluginClient {
  _FakePluginClient({required this.manifest, this.error});

  @override
  final PluginManifest manifest;
  final Object? error;
  bool checked = false;

  @override
  Future<List<CheckResult>> check(CheckRequest request) async {
    checked = true;
    if (error case final Object error) throw error;
    return const [
      CheckResult(
        checkId: 'remote.policy',
        status: CheckStatus.pass,
        summary: 'ok',
      ),
    ];
  }
}
