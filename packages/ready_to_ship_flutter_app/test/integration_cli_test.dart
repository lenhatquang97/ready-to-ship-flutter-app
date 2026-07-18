import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  test(
    'doctor returns a ready JSON report through bundled child processes',
    () async {
      final project = Directory.systemTemp.createTempSync('ready-e2e-');
      addTearDown(() => project.deleteSync(recursive: true));
      _writeReadyFixture(project.path);
      final bin = p.absolute(
        'packages/ready_to_ship_flutter_app/bin/ready_to_ship_flutter_app.dart',
      );
      final configFile = File('${project.path}/.ready_to_ship.yaml');
      final lockFile = File('${project.path}/ready_to_ship.lock');
      final configBytes = configFile.readAsStringSync();
      final lockBytes = lockFile.readAsStringSync();
      final environment = Map<String, String>.of(Platform.environment)
        ..remove('OPENAI_API_KEY');

      final process = await Process.run(
        Platform.resolvedExecutable,
        [bin, 'doctor', '--format', 'json'],
        workingDirectory: project.path,
        environment: environment,
        includeParentEnvironment: false,
      );

      expect(process.stderr, isEmpty);
      expect(process.exitCode, 0);
      final report = jsonDecode(process.stdout as String) as Map;
      expect(report['ready'], isTrue);
      expect(report['score'], 100);
      expect((report['results'] as List).length, greaterThan(10));
      expect(configFile.readAsStringSync(), configBytes);
      expect(lockFile.readAsStringSync(), lockBytes);
    },
  );
}

void _writeReadyFixture(String root) {
  File('$root/pubspec.yaml').writeAsStringSync('''
name: production_app
version: 1.0.0+1
environment:
  sdk: ^3.11.0
dependencies:
  flutter:
    sdk: flutter
''');
  Directory('$root/android/app/src/main').createSync(recursive: true);
  File('$root/android/app/build.gradle').writeAsStringSync('''
android { compileSdkVersion 35
  defaultConfig { applicationId "dev.ready.production"; targetSdkVersion 35 }
  signingConfigs { release { storeFile file("upload.jks") } }
  buildTypes { release { signingConfig signingConfigs.release } }
}
''');
  File(
    '$root/android/app/src/main/AndroidManifest.xml',
  ).writeAsStringSync('<manifest><application /></manifest>');
  const pluginIds = ['flutter_core', 'android_release'];
  File('$root/.ready_to_ship.yaml').writeAsStringSync(
    jsonEncode({
      'threshold': 90,
      'platforms': ['android'],
      'networkAllowed': false,
      'plugins': [
        for (final id in pluginIds)
          {
            'id': id,
            'command': ['@bundled:$id'],
            if (id == 'flutter_core')
              'configuration': {'runCommands': false, 'runBuilds': false},
          },
      ],
    }),
  );
  File('$root/ready_to_ship.lock').writeAsStringSync(
    jsonEncode({
      'schemaVersion': '1.0.0',
      'plugins': [
        for (final id in pluginIds)
          {
            'id': id,
            'source': 'bundled',
            'version': '0.1.0',
            'protocol': '1.0.0',
          },
      ],
    }),
  );
}
