import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:ready_to_ship_flutter_app/ready_to_ship_flutter_app.dart';
import 'package:test/test.dart';

void main() {
  late Directory project;

  setUp(() => project = Directory.systemTemp.createTempSync('ready-cli-'));
  tearDown(() => project.deleteSync(recursive: true));

  test('init writes config and lock files with official plugins', () async {
    final out = StringBuffer();
    final exitCode = await runCli(
      const ['init'],
      currentDirectory: project.path,
      out: out,
      err: StringBuffer(),
    );

    expect(exitCode, 0);
    final config = ProjectConfig.fromYaml(
      File('${project.path}/.ready_to_ship.yaml').readAsStringSync(),
    );
    expect(config.plugins.map((plugin) => plugin.id), contains('flutter_core'));
    expect(File('${project.path}/ready_to_ship.lock').existsSync(), isTrue);
  });

  test('doctor JSON returns not-ready for a valid empty check plan', () async {
    File(
      '${project.path}/.ready_to_ship.yaml',
    ).writeAsStringSync(jsonEncode({'plugins': <Object?>[]}));
    File('${project.path}/ready_to_ship.lock').writeAsStringSync(
      jsonEncode({'schemaVersion': '1.0.0', 'plugins': <Object?>[]}),
    );
    final bin = p.absolute(
      'packages/ready_to_ship_flutter_app/bin/ready_to_ship_flutter_app.dart',
    );
    final environment = Map<String, String>.of(Platform.environment)
      ..remove('OPENAI_API_KEY');
    final process = await Process.run(
      Platform.resolvedExecutable,
      [bin, 'doctor', '--format', 'json'],
      workingDirectory: project.path,
      environment: environment,
      includeParentEnvironment: false,
    );

    expect(process.exitCode, 1, reason: process.stderr as String);
    expect((jsonDecode(process.stdout as String) as Map)['ready'], isFalse);
  });

  test(
    'doctor dispatches the interactive presenter for a capable TTY',
    () async {
      File(
        '${project.path}/.ready_to_ship.yaml',
      ).writeAsStringSync(jsonEncode({'plugins': <Object?>[]}));
      File('${project.path}/ready_to_ship.lock').writeAsStringSync(
        jsonEncode({'schemaVersion': '1.0.0', 'plugins': <Object?>[]}),
      );
      var invoked = false;

      final exitCode = await runCli(
        const ['doctor', '--tui'],
        currentDirectory: project.path,
        out: StringBuffer(),
        err: StringBuffer(),
        terminalCapabilities: const TerminalCapabilities(
          isInputTty: true,
          isOutputTty: true,
          term: 'xterm-256color',
          noColor: false,
          supportsAnsi: true,
        ),
        interactiveDoctorRunner: (run, request, initialState, useColor) async {
          invoked = true;
          expect(useColor, isTrue);
          return 7;
        },
      );

      expect(invoked, isTrue);
      expect(exitCode, 7);
    },
  );

  test('piped text never emits terminal control sequences', () async {
    File(
      '${project.path}/.ready_to_ship.yaml',
    ).writeAsStringSync(jsonEncode({'plugins': <Object?>[]}));
    File('${project.path}/ready_to_ship.lock').writeAsStringSync(
      jsonEncode({'schemaVersion': '1.0.0', 'plugins': <Object?>[]}),
    );
    final out = StringBuffer();

    await runCli(
      const ['doctor', '--no-tui', '--color', 'never'],
      currentDirectory: project.path,
      out: out,
      err: StringBuffer(),
      terminalCapabilities: const TerminalCapabilities(
        isInputTty: false,
        isOutputTty: false,
        term: null,
        noColor: true,
        supportsAnsi: false,
      ),
    );

    expect(out.toString(), isNot(contains('\x1B[?1049')));
    expect(out.toString(), isNot(contains('\x1B[?25')));
    expect(out.toString(), isNot(contains('\x1B[')));
  });

  test('invalid config returns execution error exit code', () async {
    File(
      '${project.path}/.ready_to_ship.yaml',
    ).writeAsStringSync('threshold: 101');
    final err = StringBuffer();
    final exitCode = await runCli(
      const ['doctor'],
      currentDirectory: project.path,
      out: StringBuffer(),
      err: err,
    );

    expect(exitCode, 2);
    expect(err.toString(), contains('threshold'));
  });

  test('doctor rejects a missing plugin lock', () async {
    File(
      '${project.path}/.ready_to_ship.yaml',
    ).writeAsStringSync(jsonEncode({'plugins': <Object?>[]}));
    final err = StringBuffer();

    final exitCode = await runCli(
      const ['doctor'],
      currentDirectory: project.path,
      out: StringBuffer(),
      err: err,
    );

    expect(exitCode, 2);
    expect(err.toString(), contains('ready_to_ship.lock'));
  });

  test('hosts bundled plugin manifests through the protocol', () async {
    final out = StringBuffer();
    final exitCode = await runCli(
      const ['_plugin', 'android_release', '--manifest'],
      currentDirectory: project.path,
      out: out,
      err: StringBuffer(),
    );

    expect(exitCode, 0);
    expect((jsonDecode(out.toString()) as Map)['id'], 'android_release');
  });
}
