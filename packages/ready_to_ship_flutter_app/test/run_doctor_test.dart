import 'dart:async';

import 'package:ready_to_ship_core/ready_to_ship_core.dart';
import 'package:ready_to_ship_flutter_app/ready_to_ship_flutter_app.dart';
import 'package:ready_to_ship_plugin_sdk/ready_to_ship_plugin_sdk.dart';
import 'package:test/test.dart';

void main() {
  test('streams plugin lifecycle before the completed report', () async {
    final run = StreamingDoctorRun(
      config: ProjectConfig(
        plugins: const [
          PluginConfig(id: 'one', command: ['one']),
          PluginConfig(id: 'two', command: ['two']),
        ],
      ),
      clients: {'one': _EventPlugin('one'), 'two': _EventPlugin('two')},
    );

    final events = await run
        .execute(const DoctorRunRequest(projectRoot: '/tmp/app'))
        .toList();

    expect(events.first, isA<DoctorRunStarted>());
    expect(events.whereType<PluginRunStarted>(), hasLength(2));
    expect(events.whereType<PluginRunCompleted>(), hasLength(2));
    expect(events.last, isA<DoctorRunCompleted>());
  });

  test('cancellation stops cancellable clients and emits cancelled', () async {
    final client = _EventPlugin('slow', waitForCancel: true);
    final run = StreamingDoctorRun(
      config: ProjectConfig(
        plugins: const [
          PluginConfig(id: 'slow', command: ['slow']),
        ],
      ),
      clients: {'slow': client},
    );
    final eventsFuture = run
        .execute(const DoctorRunRequest(projectRoot: '/tmp/app'))
        .toList();
    await client.started.future;

    await run.cancel();
    final events = await eventsFuture;

    expect(client.cancelled, isTrue);
    expect(events.last, isA<DoctorRunCancelled>());
  });
}

final class _EventPlugin implements CancellablePluginClient {
  _EventPlugin(this.id, {this.waitForCancel = false});
  final String id;
  final bool waitForCancel;
  final started = Completer<void>();
  final release = Completer<void>();
  bool cancelled = false;

  @override
  PluginManifest get manifest => PluginManifest(
    id: id,
    name: id,
    version: '1.0.0',
    protocolVersion: protocolVersion,
    supportedPlatforms: const {'android', 'ios'},
    requiresNetwork: false,
    checks: [
      CheckDefinition(
        id: '$id.check',
        title: id,
        category: 'test',
        defaultWeight: 1,
      ),
    ],
  );

  @override
  Future<List<CheckResult>> check(CheckRequest request) async {
    if (!started.isCompleted) started.complete();
    if (waitForCancel) await release.future;
    return [
      CheckResult(
        checkId: '$id.check',
        status: CheckStatus.pass,
        summary: 'ok',
      ),
    ];
  }

  @override
  Future<void> cancel() async {
    cancelled = true;
    if (!release.isCompleted) release.complete();
  }
}
