import 'dart:convert';
import 'dart:io';

import 'package:ready_to_ship_plugin_sdk/ready_to_ship_plugin_sdk.dart';
import 'package:ready_to_ship_policy_intelligence/ready_to_ship_policy_intelligence.dart';
import 'package:test/test.dart';

void main() {
  test(
    'writes cited AI output as advisory proposals without storing the key',
    () async {
      final project = Directory.systemTemp.createTempSync('policy-plugin-');
      addTearDown(() => project.deleteSync(recursive: true));
      final plugin = PolicyIntelligencePlugin(
        fetchSource: (uri) async => '<html>Apps must target API 36.</html>',
        analyzePolicy: (content, source, model, apiKey) async {
          expect(apiKey, 'top-secret');
          expect(model, 'gpt-5-mini');
          return [
            {
              'title': 'Target API update',
              'rule': {'checkId': 'android.target_api', 'minimum': 36},
            },
          ];
        },
        apiKeyProvider: () => 'top-secret',
        now: () => DateTime.utc(2026, 7, 18),
      );

      final results = await plugin.check(
        CheckRequest(
          protocolVersion: protocolVersion,
          projectRoot: project.path,
          platforms: const {'android'},
          offline: false,
          configuration: const {
            'sources': [
              'https://support.google.com/googleplay/android-developer/topic/9858052',
            ],
          },
        ),
      );

      expect(results.single.status, CheckStatus.warning);
      final cache = File(
        '${project.path}/.dart_tool/ready_to_ship/policy_proposals.json',
      ).readAsStringSync();
      expect(cache, isNot(contains('top-secret')));
      final proposal =
          ((jsonDecode(cache) as Map)['proposals'] as List).single as Map;
      expect(proposal['status'], 'advisory');
      expect(proposal['sourceUrl'], startsWith('https://support.google.com/'));
      expect(proposal['contentHash'], isNotEmpty);
    },
  );

  test('rejects a source outside the official allowlist', () async {
    final project = Directory.systemTemp.createTempSync('policy-host-');
    addTearDown(() => project.deleteSync(recursive: true));
    final plugin = PolicyIntelligencePlugin(
      fetchSource: (uri) async => 'malicious',
      analyzePolicy: (content, source, model, apiKey) async => const [],
      apiKeyProvider: () => 'key',
    );

    expect(
      () => plugin.check(
        CheckRequest(
          protocolVersion: protocolVersion,
          projectRoot: project.path,
          platforms: const {'android'},
          offline: false,
          configuration: const {
            'sources': ['https://evil.example/policy'],
          },
        ),
      ),
      throwsA(isA<FormatException>()),
    );
  });
}
