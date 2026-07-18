import 'dart:io';

import 'package:ready_to_ship_flutter_core/ready_to_ship_flutter_core.dart';
import 'package:ready_to_ship_plugin_sdk/ready_to_ship_plugin_sdk.dart';
import 'package:test/test.dart';

void main() {
  test('reports project metadata and configured command outcomes', () async {
    final project = Directory.systemTemp.createTempSync('flutter-core-');
    addTearDown(() => project.deleteSync(recursive: true));
    File('${project.path}/pubspec.yaml').writeAsStringSync('''
name: example
version: 1.2.0+7
environment:
  sdk: ^3.11.0
dependencies:
  flutter:
    sdk: flutter
''');
    Directory('${project.path}/test').createSync();
    File('${project.path}/test/app_test.dart').writeAsStringSync('// test');

    final plugin = FlutterCorePlugin(
      commandRunner: (executable, arguments, workingDirectory) async =>
          arguments.first == 'analyze' ? 0 : 0,
      trackedFiles: (_) async => const [],
    );
    final results = await plugin.check(
      CheckRequest(
        protocolVersion: protocolVersion,
        projectRoot: project.path,
        platforms: const {'android'},
        offline: true,
        configuration: const {'runBuilds': false},
      ),
    );

    expect(plugin.manifest.supportedPlatforms, {'android'});
    expect(plugin.manifest.checks, hasLength(7));
    expect(results, hasLength(7));
    expect(_result(results, 'flutter.project').status, CheckStatus.pass);
    expect(_result(results, 'flutter.version').status, CheckStatus.pass);
    expect(_result(results, 'flutter.analyze').status, CheckStatus.pass);
    expect(
      _result(results, 'flutter.android_build').status,
      CheckStatus.skipped,
    );
  });

  test('fails when a likely secret is tracked', () async {
    final project = Directory.systemTemp.createTempSync('flutter-secret-');
    addTearDown(() => project.deleteSync(recursive: true));
    File(
      '${project.path}/pubspec.yaml',
    ).writeAsStringSync('name: app\nversion: 1.0.0+1');
    final plugin = FlutterCorePlugin(
      commandRunner: (executable, arguments, workingDirectory) async => 0,
      trackedFiles: (_) async => const ['android/release.jks'],
    );

    final results = await plugin.check(
      CheckRequest(
        protocolVersion: protocolVersion,
        projectRoot: project.path,
        platforms: const {'android'},
        offline: false,
        configuration: const {'runBuilds': false},
      ),
    );

    expect(_result(results, 'flutter.secrets').status, CheckStatus.fail);
    expect(_result(results, 'flutter.secrets').evidence, [
      'android/release.jks',
    ]);
  });

  test('exposes app version as structured metadata', () async {
    final project = Directory.systemTemp.createTempSync('flutter-version-');
    addTearDown(() => project.deleteSync(recursive: true));
    File('${project.path}/pubspec.yaml').writeAsStringSync('''
name: example
version: 1.0.0+1
dependencies:
  flutter:
    sdk: flutter
''');
    final plugin = FlutterCorePlugin(
      commandRunner: (executable, arguments, workingDirectory) async => 0,
      trackedFiles: (_) async => const [],
    );

    final results = await plugin.check(
      CheckRequest(
        protocolVersion: protocolVersion,
        projectRoot: project.path,
        platforms: const {'android'},
        offline: true,
        configuration: const {'runCommands': false, 'runBuilds': false},
      ),
    );

    final byId = {for (final result in results) result.checkId: result};
    expect(byId['flutter.version']!.metadata, {'appVersion': '1.0.0+1'});
  });
}

CheckResult _result(List<CheckResult> results, String id) =>
    results.singleWhere((result) => result.checkId == id);
