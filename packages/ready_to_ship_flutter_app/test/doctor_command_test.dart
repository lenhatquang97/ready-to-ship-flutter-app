import 'dart:convert';
import 'dart:io';

import 'package:args/args.dart';
import 'package:path/path.dart' as p;
import 'package:ready_to_ship_flutter_app/ready_to_ship_flutter_app.dart';
import 'package:ready_to_ship_flutter_app/src/commands/doctor_command.dart';
import 'package:ready_to_ship_plugin_sdk/ready_to_ship_plugin_sdk.dart';
import 'package:test/test.dart';

void main() {
  late Directory project;

  setUp(() => project = Directory.systemTemp.createTempSync('doctor-command-'));
  tearDown(() => project.deleteSync(recursive: true));

  test(
    'doctor without an API key preserves normal behavior and project files',
    () async {
      const configBytes = '''
# User formatting and comments must survive doctor.
threshold: 90
plugins: []
''';
      const lockBytes = '''{
  "schemaVersion": "1.0.0",
  "plugins": []
}
''';
      final configFile = File('${project.path}/.ready_to_ship.yaml')
        ..writeAsStringSync(configBytes);
      final lockFile = File('${project.path}/ready_to_ship.lock')
        ..writeAsStringSync(lockBytes);
      final bin = p.absolute(
        'packages/ready_to_ship_flutter_app/bin/ready_to_ship_flutter_app.dart',
      );
      final environment = Map<String, String>.of(Platform.environment)
        ..['OPENAI_API_KEY'] = '   ';

      final process = await Process.run(
        Platform.resolvedExecutable,
        [bin, 'doctor', '--format', 'json'],
        workingDirectory: project.path,
        environment: environment,
        includeParentEnvironment: false,
      );

      expect(process.exitCode, 1, reason: process.stderr as String);
      expect(process.stderr, isEmpty);
      final report = (jsonDecode(process.stdout as String) as Map)
          .cast<String, Object?>();
      final results = (report['results']! as List<Object?>)
          .cast<Map<Object?, Object?>>();
      expect(results, isEmpty);
      expect(configFile.readAsStringSync(), configBytes);
      expect(lockFile.readAsStringSync(), lockBytes);
    },
  );

  test(
    'non-empty API key resolves and loads bundled policy without a lock entry',
    () async {
      const configBytes = 'threshold: 90\nplugins: []\n';
      const lockBytes = '{"schemaVersion":"1.0.0","plugins":[]}\n';
      final configFile = File('${project.path}/.ready_to_ship.yaml')
        ..writeAsStringSync(configBytes);
      final lockFile = File('${project.path}/ready_to_ship.lock')
        ..writeAsStringSync(lockBytes);
      final resolvedCommands = <List<String>>[];
      final loadedCommands = <List<String>>[];
      final policy = _FakePolicyClient();
      final command = DoctorCommand(
        resolvePluginCommand: (command) {
          resolvedCommands.add(command);
          return ['resolved-policy'];
        },
        pluginClientLoader: (command) async {
          loadedCommands.add(command);
          return policy;
        },
        environment: const {'OPENAI_API_KEY': '  integration-key  '},
      );
      final out = StringBuffer();
      final err = StringBuffer();

      final exitCode = await command.run(
        root: project.path,
        arguments: _doctorArguments(),
        out: out,
        err: err,
        capabilities: const TerminalCapabilities(
          isInputTty: false,
          isOutputTty: false,
          term: null,
          noColor: true,
          supportsAnsi: false,
        ),
      );

      expect(exitCode, 0);
      expect(err, isEmpty);
      expect(resolvedCommands, [
        ['@bundled:policy_intelligence'],
      ]);
      expect(loadedCommands, [
        ['resolved-policy'],
      ]);
      expect(policy.request, isNotNull);
      expect(policy.request!.offline, isFalse);
      expect(
        policy.request!.configuration['appSnapshot'],
        isA<Map<String, Object?>>(),
      );
      expect(configFile.readAsStringSync(), configBytes);
      expect(lockFile.readAsStringSync(), lockBytes);
      expect((jsonDecode(out.toString()) as Map)['ready'], isTrue);
    },
  );

  test('explicit policy configuration still requires its lock entry', () async {
    const configBytes = '''
plugins:
  - id: policy_intelligence
    command: [custom-policy]
    configuration:
      model: custom-model
''';
    const lockBytes = '{"schemaVersion":"1.0.0","plugins":[]}\n';
    final configFile = File('${project.path}/.ready_to_ship.yaml')
      ..writeAsStringSync(configBytes);
    final lockFile = File('${project.path}/ready_to_ship.lock')
      ..writeAsStringSync(lockBytes);
    final bin = p.absolute(
      'packages/ready_to_ship_flutter_app/bin/ready_to_ship_flutter_app.dart',
    );

    final process = await Process.run(Platform.resolvedExecutable, [
      bin,
      'doctor',
      '--format',
      'json',
      '--offline',
    ], workingDirectory: project.path);

    expect(process.exitCode, 2);
    expect(
      process.stderr,
      contains(
        'Plugin policy_intelligence is not present in ready_to_ship.lock',
      ),
    );
    expect(configFile.readAsStringSync(), configBytes);
    expect(lockFile.readAsStringSync(), lockBytes);
  });
}

ArgResults _doctorArguments() =>
    (ArgParser()
          ..addOption('format', defaultsTo: 'json')
          ..addFlag('tui', negatable: false)
          ..addFlag('no-tui', negatable: false)
          ..addOption('color', defaultsTo: 'never')
          ..addFlag('offline', negatable: false))
        .parse(const ['--format', 'json']);

final class _FakePolicyClient implements PluginClient {
  CheckRequest? request;

  @override
  PluginManifest get manifest => const PluginManifest(
    id: 'policy_intelligence',
    name: 'Policy intelligence',
    version: '0.1.0',
    protocolVersion: protocolVersion,
    supportedPlatforms: {'android'},
    requiresNetwork: true,
    checks: [
      CheckDefinition(
        id: 'policy.store_updates',
        title: 'Store policy updates',
        category: 'policy',
        defaultWeight: 10,
      ),
    ],
  );

  @override
  Future<List<CheckResult>> check(CheckRequest request) async {
    this.request = request;
    return const [
      CheckResult(
        checkId: 'policy.store_updates',
        status: CheckStatus.pass,
        summary: 'Policy current',
      ),
    ];
  }
}
