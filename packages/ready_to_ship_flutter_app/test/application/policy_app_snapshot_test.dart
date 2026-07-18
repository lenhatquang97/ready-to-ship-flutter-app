import 'package:ready_to_ship_flutter_app/ready_to_ship_flutter_app.dart';
import 'package:ready_to_ship_plugin_sdk/ready_to_ship_plugin_sdk.dart';
import 'package:test/test.dart';

void main() {
  test('allowlists metadata and excludes private diagnostic content', () {
    final snapshot = buildPolicyAppSnapshot(
      results: [
        const CheckResult(
          checkId: 'android.application_id',
          status: CheckStatus.pass,
          summary: 'contains top-secret and /private/project/path',
          metadata: {
            'applicationId': 'dev.ready.app',
            'unexpectedSource': 'class Secret {}',
          },
        ),
      ],
      secretValues: const ['top-secret'],
    );

    expect(snapshot.toJson()['applicationId'], 'dev.ready.app');
    expect(snapshot.canonicalJson, isNot(contains('top-secret')));
    expect(snapshot.canonicalJson, isNot(contains('Secret')));
    expect(snapshot.canonicalJson, isNot(contains('/private/project/path')));
    expect(snapshot.toJson()['checks'], [
      {'checkId': 'android.application_id', 'status': 'pass'},
    ]);
  });

  test('produces the same hash regardless of result ordering', () {
    final results = [
      const CheckResult(
        checkId: 'flutter.version',
        status: CheckStatus.pass,
        summary: 'App version is 1.0.0+1.',
        metadata: {'appVersion': '1.0.0+1'},
      ),
      const CheckResult(
        checkId: 'android.target_api',
        status: CheckStatus.pass,
        summary: 'Target API is 35.',
        metadata: {'targetApi': 35, 'acceptedMinimum': 35},
      ),
    ];

    final first = buildPolicyAppSnapshot(
      results: results,
      secretValues: const [],
    );
    final second = buildPolicyAppSnapshot(
      results: results.reversed.toList(),
      secretValues: const [],
    );

    expect(first.canonicalJson, second.canonicalJson);
    expect(first.sha256Hash, second.sha256Hash);
  });

  test('redacts secrets retained in allowed metadata', () {
    final snapshot = buildPolicyAppSnapshot(
      results: [
        const CheckResult(
          checkId: 'android.application_id',
          status: CheckStatus.pass,
          summary: 'Application ID is dev.top.secret.app.',
          metadata: {'applicationId': 'dev.top.secret.app'},
        ),
      ],
      secretValues: const ['top.secret'],
    );

    expect(snapshot.canonicalJson, isNot(contains('top.secret')));
    expect(snapshot.toJson()['applicationId'], 'dev.[REDACTED].app');
  });

  test('drops malformed and privacy-sensitive allowlisted metadata', () {
    final snapshot = buildPolicyAppSnapshot(
      results: [
        const CheckResult(
          checkId: 'flutter.version',
          status: CheckStatus.pass,
          summary: 'ignored',
          metadata: {'appVersion': 'class Secret {}\nAPI_KEY=credential'},
        ),
        const CheckResult(
          checkId: 'android.application_id',
          status: CheckStatus.pass,
          summary: 'ignored',
          metadata: {'applicationId': 'dev.ready.app/private/path'},
        ),
        const CheckResult(
          checkId: 'android.target_api',
          status: CheckStatus.pass,
          summary: 'ignored',
          metadata: {'targetApi': '35', 'acceptedMinimum': -1},
        ),
        const CheckResult(
          checkId: 'android.signing',
          status: CheckStatus.pass,
          summary: 'ignored',
          metadata: {'releaseSigningPresent': 1},
        ),
        const CheckResult(
          checkId: 'android.network_security',
          status: CheckStatus.pass,
          summary: 'ignored',
          metadata: {'cleartextTrafficEnabled': 'false'},
        ),
        CheckResult(
          checkId: 'android.permission_disclosures',
          status: CheckStatus.pass,
          summary: 'ignored',
          metadata: {
            'declaredDangerousPermissions': [
              'android.permission.CAMERA',
              '/private/project/path',
            ],
            'undisclosedPermissions': List.filled(
              65,
              'android.permission.CAMERA',
            ),
          },
        ),
        const CheckResult(
          checkId: 'android.exported_components',
          status: CheckStatus.pass,
          summary: 'ignored',
          metadata: {'exportedComponentCount': -1},
        ),
      ],
      secretValues: const [],
    );

    expect(snapshot.toJson().keys, {'schemaVersion', 'checks'});
    expect(snapshot.canonicalJson, isNot(contains('Secret')));
    expect(snapshot.canonicalJson, isNot(contains('API_KEY')));
    expect(snapshot.canonicalJson, isNot(contains('credential')));
    expect(snapshot.canonicalJson, isNot(contains('/private/project/path')));
  });

  test('does not change after source or returned JSON is mutated', () {
    final source = <String, Object?>{
      'nested': <String, Object?>{
        'items': <String>['one'],
      },
    };
    final snapshot = PolicyAppSnapshot(source);
    final canonicalJson = snapshot.canonicalJson;
    final sha256Hash = snapshot.sha256Hash;

    ((source['nested']! as Map)['items']! as List).add('source mutation');
    final returnedJson = snapshot.toJson();
    ((returnedJson['nested']! as Map)['items']! as List).add(
      'returned mutation',
    );

    expect(snapshot.canonicalJson, canonicalJson);
    expect(snapshot.sha256Hash, sha256Hash);
  });

  test('normalizes overlapping secrets before redaction', () {
    final results = [
      const CheckResult(
        checkId: 'android.application_id',
        status: CheckStatus.pass,
        summary: 'ignored',
        metadata: {'applicationId': 'dev.top.secret.app'},
      ),
    ];

    final first = buildPolicyAppSnapshot(
      results: results,
      secretValues: const ['secret', 'top.secret'],
    );
    final second = buildPolicyAppSnapshot(
      results: results,
      secretValues: const ['top.secret', 'secret'],
    );

    expect(first.canonicalJson, second.canonicalJson);
    expect(first.sha256Hash, second.sha256Hash);
    expect(first.canonicalJson, isNot(contains('top.secret')));
    expect(first.canonicalJson, isNot(contains('secret')));
  });

  test('drops unknown check IDs before they reach the snapshot', () {
    final snapshot = buildPolicyAppSnapshot(
      results: const [
        CheckResult(
          checkId: 'class Secret {}',
          status: CheckStatus.pass,
          summary: 'ignored',
        ),
        CheckResult(
          checkId: '/private/project/path',
          status: CheckStatus.pass,
          summary: 'ignored',
        ),
        CheckResult(
          checkId: 'OPENAI_API_KEY=credential\n',
          status: CheckStatus.pass,
          summary: 'ignored',
        ),
      ],
      secretValues: const [],
    );

    expect(snapshot.toJson()['checks'], isEmpty);
    expect(snapshot.canonicalJson, isNot(contains('Secret')));
    expect(snapshot.canonicalJson, isNot(contains('/private/project/path')));
    expect(snapshot.canonicalJson, isNot(contains('OPENAI_API_KEY')));
    expect(snapshot.canonicalJson, isNot(contains('credential')));
  });

  test('omits ambiguous duplicate IDs independently of result ordering', () {
    const duplicatePass = CheckResult(
      checkId: 'android.application_id',
      status: CheckStatus.pass,
      summary: 'ignored',
      metadata: {'applicationId': 'dev.ready.one'},
    );
    const duplicateFail = CheckResult(
      checkId: 'android.application_id',
      status: CheckStatus.fail,
      summary: 'ignored',
      metadata: {'applicationId': 'dev.ready.two'},
    );
    const unique = CheckResult(
      checkId: 'flutter.version',
      status: CheckStatus.pass,
      summary: 'ignored',
      metadata: {'appVersion': '1.0.0+1'},
    );

    final first = buildPolicyAppSnapshot(
      results: const [duplicatePass, unique, duplicateFail],
      secretValues: const [],
    );
    final second = buildPolicyAppSnapshot(
      results: const [duplicateFail, unique, duplicatePass],
      secretValues: const [],
    );

    expect(first.canonicalJson, second.canonicalJson);
    expect(first.sha256Hash, second.sha256Hash);
    expect(first.toJson().containsKey('applicationId'), isFalse);
    expect(first.toJson()['checks'], [
      {'checkId': 'flutter.version', 'status': 'pass'},
    ]);
  });
}
