import 'dart:convert';

import 'package:ready_to_ship_flutter_app/ready_to_ship_flutter_app.dart';
import 'package:ready_to_ship_plugin_sdk/ready_to_ship_plugin_sdk.dart';
import 'package:test/test.dart';

void main() {
  const manifest = PluginManifest(
    id: 'fixture',
    name: 'Fixture',
    version: '1.0.0',
    protocolVersion: protocolVersion,
    supportedPlatforms: {'android'},
    requiresNetwork: false,
    checks: [],
  );

  test('loads manifest and sends a JSON check request', () async {
    String? checkInput;
    final executor = _FakeExecutor((command, input) async {
      if (command.last == '--manifest') {
        return CommandOutput(
          exitCode: 0,
          stdout: jsonEncode(manifest.toJson()),
        );
      }
      checkInput = input;
      return CommandOutput(
        exitCode: 0,
        stdout: jsonEncode({
          'protocolVersion': protocolVersion,
          'results': [
            {'checkId': 'fixture.check', 'status': 'pass', 'summary': 'ok'},
          ],
        }),
      );
    });

    final client = await ProcessPluginClient.load(
      command: const ['fixture'],
      executor: executor.call,
    );
    final results = await client.check(
      const CheckRequest(
        protocolVersion: protocolVersion,
        projectRoot: '/tmp/app',
        platforms: {'android'},
        offline: false,
      ),
    );

    expect(client.manifest, manifest);
    expect(results.single.status, CheckStatus.pass);
    expect(jsonDecode(checkInput!)['projectRoot'], '/tmp/app');
  });

  test('rejects oversized plugin output', () async {
    final executor = _FakeExecutor(
      (command, input) async => CommandOutput(
        exitCode: 0,
        stdout: '${jsonEncode(manifest.toJson())}${'x' * 100}',
      ),
    );

    expect(
      () => ProcessPluginClient.load(
        command: const ['fixture'],
        executor: executor.call,
        maxOutputBytes: 10,
      ),
      throwsA(isA<PluginException>()),
    );
  });
}

final class _FakeExecutor {
  _FakeExecutor(this.handler);

  final Future<CommandOutput> Function(List<String>, String?) handler;

  Future<CommandOutput> call(
    List<String> command, {
    String? input,
    Duration timeout = const Duration(minutes: 5),
  }) => handler(command, input);
}
