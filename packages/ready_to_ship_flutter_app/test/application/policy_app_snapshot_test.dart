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
          checkId: 'flutter.version',
          status: CheckStatus.pass,
          summary: 'App version is top-secret.',
          metadata: {'appVersion': 'top-secret'},
        ),
      ],
      secretValues: const ['top-secret'],
    );

    expect(snapshot.canonicalJson, isNot(contains('top-secret')));
    expect(snapshot.toJson()['appVersion'], '[REDACTED]');
  });
}
