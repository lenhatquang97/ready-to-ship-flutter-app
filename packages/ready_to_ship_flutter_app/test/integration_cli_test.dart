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

      final process = await Process.run(Platform.resolvedExecutable, [
        bin,
        'doctor',
        '--format',
        'json',
      ], workingDirectory: project.path);

      expect(process.stderr, isEmpty);
      expect(process.exitCode, 0);
      final report = jsonDecode(process.stdout as String) as Map;
      expect(report['ready'], isTrue);
      expect(report['score'], 100);
      expect((report['results'] as List).length, greaterThan(20));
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
  Directory('$root/ios/Runner.xcodeproj').createSync(recursive: true);
  Directory('$root/ios/Runner').createSync(recursive: true);
  File('$root/ios/Runner.xcodeproj/project.pbxproj').writeAsStringSync(
    'PRODUCT_BUNDLE_IDENTIFIER = dev.ready.production;\nCODE_SIGN_STYLE = Automatic;',
  );
  File('$root/ios/Runner/Info.plist').writeAsStringSync('''
<plist><dict>
<key>NSCameraUsageDescription</key><string>Scan documents selected by the user.</string>
</dict></plist>
''');
  const pluginIds = [
    'flutter_core',
    'android_release',
    'ios_release',
    'manual_release',
  ];
  const manualIds = [
    'manual.privacy_policy',
    'manual.terms',
    'manual.support_contact',
    'manual.store_assets',
    'manual.android_closed_testing',
    'manual.ios_review_readiness',
    'manual.regression_testing',
  ];
  File('$root/.ready_to_ship.yaml').writeAsStringSync(
    jsonEncode({
      'threshold': 90,
      'platforms': ['android', 'ios'],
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
      'attestations': {
        for (final id in manualIds)
          id: {
            'status': 'complete',
            'evidence': 'reviewed:$id',
            'reviewedAt': DateTime.now().toUtc().toIso8601String(),
            'appVersion': '1.0.0+1',
          },
      },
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
