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
    supportedPlatforms: {'android', 'ios'},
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
