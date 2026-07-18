import 'dart:io';

import 'package:ready_to_ship_manual_release/ready_to_ship_manual_release.dart';
import 'package:ready_to_ship_plugin_sdk/ready_to_ship_plugin_sdk.dart';
import 'package:test/test.dart';

void main() {
  test(
    'accepts current evidence and rejects stale app-version evidence',
    () async {
      final project = Directory.systemTemp.createTempSync('manual-release-');
      addTearDown(() => project.deleteSync(recursive: true));
      File(
        '${project.path}/pubspec.yaml',
      ).writeAsStringSync('name: app\nversion: 2.0.0+8');
      final plugin = ManualReleasePlugin(now: () => DateTime.utc(2026, 7, 18));
      final results = await plugin.check(
        CheckRequest(
          protocolVersion: protocolVersion,
          projectRoot: project.path,
          platforms: const {'android', 'ios'},
          offline: false,
          configuration: const {
            'attestations': {
              'manual.privacy_policy': {
                'status': 'complete',
                'evidence': 'https://example.com/privacy',
                'reviewedAt': '2026-07-01',
                'appVersion': '2.0.0+8',
              },
              'manual.terms': {
                'status': 'complete',
                'evidence': 'https://example.com/terms',
                'reviewedAt': '2026-07-01',
                'appVersion': '1.0.0+1',
              },
            },
          },
        ),
      );

      expect(
        _result(results, 'manual.privacy_policy').status,
        CheckStatus.pass,
      );
      expect(_result(results, 'manual.terms').status, CheckStatus.manual);
    },
  );
}

CheckResult _result(List<CheckResult> results, String id) =>
    results.singleWhere((result) => result.checkId == id);
