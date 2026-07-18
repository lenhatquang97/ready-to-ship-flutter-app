import 'dart:io';

import 'package:ready_to_ship_playbook/ready_to_ship_playbook.dart';
import 'package:ready_to_ship_plugin_sdk/ready_to_ship_plugin_sdk.dart';
import 'package:test/test.dart';

void main() {
  test('only scores enabled profiles and detects Firebase setup', () async {
    final project = Directory.systemTemp.createTempSync('playbook-');
    addTearDown(() => project.deleteSync(recursive: true));
    File('${project.path}/pubspec.yaml').writeAsStringSync('''
dependencies:
  firebase_core: any
  firebase_auth: any
  firebase_analytics: any
  firebase_crashlytics: any
  firebase_app_check: any
''');
    Directory('${project.path}/android/app').createSync(recursive: true);
    File(
      '${project.path}/android/app/google-services.json',
    ).writeAsStringSync('{}');
    Directory('${project.path}/ios/Runner').createSync(recursive: true);
    File(
      '${project.path}/ios/Runner/GoogleService-Info.plist',
    ).writeAsStringSync('<plist/>');

    final results = await PlaybookPlugin().check(
      CheckRequest(
        protocolVersion: protocolVersion,
        projectRoot: project.path,
        platforms: const {'android', 'ios'},
        offline: false,
        configuration: const {
          'profiles': ['firebase'],
        },
      ),
    );

    expect(_result(results, 'playbook.firebase').status, CheckStatus.pass);
    expect(_result(results, 'playbook.ci').status, CheckStatus.skipped);
  });

  test('reports missing RevenueCat and AdMob dependencies', () async {
    final project = Directory.systemTemp.createTempSync('playbook-money-');
    addTearDown(() => project.deleteSync(recursive: true));
    File('${project.path}/pubspec.yaml').writeAsStringSync('name: app');

    final results = await PlaybookPlugin().check(
      CheckRequest(
        protocolVersion: protocolVersion,
        projectRoot: project.path,
        platforms: const {'android'},
        offline: false,
        configuration: const {
          'profiles': ['monetization'],
        },
      ),
    );

    expect(_result(results, 'playbook.monetization').status, CheckStatus.fail);
  });
}

CheckResult _result(List<CheckResult> results, String id) =>
    results.singleWhere((result) => result.checkId == id);
