import 'dart:convert';
import 'dart:io';

import 'package:ready_to_ship_flutter_app/ready_to_ship_flutter_app.dart';
import 'package:ready_to_ship_plugin_sdk/ready_to_ship_plugin_sdk.dart';
import 'package:test/test.dart';

void main() {
  late Directory project;
  setUp(() {
    project = Directory.systemTemp.createTempSync('ready-lifecycle-');
    File(
      '${project.path}/.ready_to_ship.yaml',
    ).writeAsStringSync(jsonEncode(ProjectConfig().toJson()));
    File('${project.path}/ready_to_ship.lock').writeAsStringSync(
      jsonEncode({'schemaVersion': '1.0.0', 'plugins': <Object?>[]}),
    );
  });
  tearDown(() => project.deleteSync(recursive: true));

  test('adds a Pub plugin using its verified manifest identity', () async {
    const manifest = PluginManifest(
      id: 'firebase',
      name: 'Firebase checks',
      version: '1.2.0',
      protocolVersion: protocolVersion,
      supportedPlatforms: {'android', 'ios'},
      requiresNetwork: false,
      checks: [],
    );
    final commands = <List<String>>[];
    final manager = PluginManager(
      executor: (command, {input, timeout = const Duration(minutes: 5)}) async {
        commands.add(command);
        if (command.contains('--manifest')) {
          return CommandOutput(
            exitCode: 0,
            stdout: jsonEncode(manifest.toJson()),
          );
        }
        return const CommandOutput(exitCode: 0, stdout: '');
      },
      dartExecutable: 'dart',
    );

    await manager.add(project.path, 'ready_to_ship_firebase', version: '1.2.0');

    final config = ProjectConfig.fromYaml(
      File('${project.path}/.ready_to_ship.yaml').readAsStringSync(),
    );
    expect(config.plugins.single.id, 'firebase');
    expect(commands.first, [
      'dart',
      'pub',
      'global',
      'activate',
      'ready_to_ship_firebase',
      '1.2.0',
    ]);
    final lock =
        jsonDecode(
              File('${project.path}/ready_to_ship.lock').readAsStringSync(),
            )
            as Map;
    expect((lock['plugins'] as List).single['version'], '1.2.0');
  });

  test('removes plugin from config and lock', () async {
    final config = ProjectConfig(
      plugins: const [
        PluginConfig(id: 'x', command: ['x']),
      ],
    );
    File(
      '${project.path}/.ready_to_ship.yaml',
    ).writeAsStringSync(jsonEncode(config.toJson()));
    File('${project.path}/ready_to_ship.lock').writeAsStringSync(
      jsonEncode({
        'schemaVersion': '1.0.0',
        'plugins': [
          {'id': 'x', 'version': '1.0.0'},
        ],
      }),
    );

    await PluginManager().remove(project.path, 'x');

    expect(
      ProjectConfig.fromYaml(
        File('${project.path}/.ready_to_ship.yaml').readAsStringSync(),
      ).plugins,
      isEmpty,
    );
  });
}
