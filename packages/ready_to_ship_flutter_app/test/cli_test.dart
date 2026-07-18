import 'dart:convert';
import 'dart:io';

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
    final out = StringBuffer();
    final exitCode = await runCli(
      const ['doctor', '--format', 'json'],
      currentDirectory: project.path,
      out: out,
      err: StringBuffer(),
    );

    expect(exitCode, 1);
    expect((jsonDecode(out.toString()) as Map)['ready'], isFalse);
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
