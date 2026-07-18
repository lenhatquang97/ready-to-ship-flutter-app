import 'dart:convert';

import 'package:ready_to_ship_plugin_sdk/ready_to_ship_plugin_sdk.dart';
import 'package:test/test.dart';

void main() {
  test('round-trips a plugin manifest through JSON', () {
    const manifest = PluginManifest(
      id: 'example',
      name: 'Example checks',
      version: '1.2.3',
      protocolVersion: protocolVersion,
      supportedPlatforms: {'android', 'ios'},
      requiresNetwork: false,
      checks: [
        CheckDefinition(
          id: 'example.release',
          title: 'Release is configured',
          category: 'release',
          defaultWeight: 5,
          critical: true,
        ),
      ],
    );

    final decoded = PluginManifest.fromJson(
      jsonDecode(jsonEncode(manifest.toJson())) as Map<String, Object?>,
    );

    expect(decoded, manifest);
  });

  test('round-trips check request and result evidence', () {
    const request = CheckRequest(
      protocolVersion: protocolVersion,
      projectRoot: '/tmp/app',
      platforms: {'android'},
      offline: true,
      configuration: {'flavor': 'production'},
      environment: {'OPENAI_API_KEY': 'available'},
    );
    const result = CheckResult(
      checkId: 'example.release',
      status: CheckStatus.warning,
      summary: 'Needs review',
      evidence: ['android/app/build.gradle'],
      remediation: 'Set a release signing configuration.',
      durationMilliseconds: 12,
      metadata: {'source': 'static'},
    );

    expect(CheckRequest.fromJson(request.toJson()), request);
    expect(CheckResult.fromJson(result.toJson()), result);
  });

  test('rejects unknown check statuses', () {
    expect(
      () => CheckResult.fromJson({
        'checkId': 'x',
        'status': 'unknown',
        'summary': 'bad',
      }),
      throwsA(isA<FormatException>()),
    );
  });
}
