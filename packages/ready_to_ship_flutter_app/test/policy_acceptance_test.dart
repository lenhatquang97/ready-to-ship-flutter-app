import 'dart:convert';
import 'dart:io';

import 'package:ready_to_ship_flutter_app/ready_to_ship_flutter_app.dart';
import 'package:test/test.dart';

void main() {
  test('accepts only a cached advisory proposal into project policy', () {
    final project = Directory.systemTemp.createTempSync('ready-policy-');
    addTearDown(() => project.deleteSync(recursive: true));
    File(
      '${project.path}/.ready_to_ship.yaml',
    ).writeAsStringSync(jsonEncode(ProjectConfig().toJson()));
    final cache = Directory('${project.path}/.dart_tool/ready_to_ship')
      ..createSync(recursive: true);
    File('${cache.path}/policy_proposals.json').writeAsStringSync(
      jsonEncode({
        'proposals': [
          {
            'id': 'google-target-api',
            'title': 'Target API requirement changed',
            'sourceUrl':
                'https://support.google.com/googleplay/android-developer/',
            'retrievedAt': '2026-07-18T00:00:00Z',
            'contentHash': 'abc',
            'rule': {'checkId': 'android.target_api', 'minimum': 35},
            'status': 'advisory',
          },
        ],
      }),
    );

    final out = StringBuffer();
    final code = acceptPolicyProposal(
      project.path,
      'google-target-api',
      out: out,
      err: StringBuffer(),
    );

    expect(code, 0);
    final config = ProjectConfig.fromYaml(
      File('${project.path}/.ready_to_ship.yaml').readAsStringSync(),
    );
    expect(config.acceptedPolicies.single['id'], 'google-target-api');
    expect(config.acceptedPolicies.single['status'], 'accepted');
  });
}
