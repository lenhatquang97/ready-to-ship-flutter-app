import 'dart:io';

import 'package:ready_to_ship_flutter_app/ready_to_ship_flutter_app.dart';
import 'package:ready_to_ship_plugin_sdk/ready_to_ship_plugin_sdk.dart';
import 'package:test/test.dart';

void main() {
  test('cancelling a process plugin kills its active check process', () async {
    final directory = Directory.systemTemp.createTempSync('ready-cancel-');
    addTearDown(() => directory.deleteSync(recursive: true));
    final script = File('${directory.path}/slow_plugin.dart')
      ..writeAsStringSync(r'''
import 'dart:async';
import 'dart:convert';
import 'dart:io';

Future<void> main(List<String> arguments) async {
  if (arguments.contains('--manifest')) {
    stdout.write(jsonEncode({
      'id': 'slow',
      'name': 'Slow',
      'version': '1.0.0',
      'protocolVersion': '1.0.0',
      'supportedPlatforms': ['android'],
      'requiresNetwork': false,
      'checks': [
        {
          'id': 'slow.check',
          'title': 'Slow',
          'category': 'test',
          'defaultWeight': 1,
          'critical': false,
          'manual': false
        }
      ]
    }));
    return;
  }
  await Future<void>.delayed(const Duration(minutes: 5));
}
''');
    final client = await ProcessPluginClient.load(
      command: [Platform.resolvedExecutable, script.path],
      timeout: const Duration(seconds: 30),
    );
    expect(client, isA<CancellablePluginClient>());

    final check = client.check(
      const CheckRequest(
        protocolVersion: protocolVersion,
        projectRoot: '/tmp/app',
        platforms: {'android'},
        offline: true,
      ),
    );
    final checkExpectation = expectLater(
      check,
      throwsA(isA<PluginException>()),
    );
    await Future<void>.delayed(const Duration(milliseconds: 250));
    await (client as CancellablePluginClient).cancel();

    await checkExpectation;
  });
}
