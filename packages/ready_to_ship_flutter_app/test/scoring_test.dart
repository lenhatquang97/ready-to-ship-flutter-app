import 'package:ready_to_ship_flutter_app/ready_to_ship_flutter_app.dart';
import 'package:ready_to_ship_plugin_sdk/ready_to_ship_plugin_sdk.dart';
import 'package:test/test.dart';

void main() {
  const definitions = [
    CheckDefinition(
      id: 'pass',
      title: 'Pass',
      category: 'core',
      defaultWeight: 4,
    ),
    CheckDefinition(
      id: 'warning',
      title: 'Warning',
      category: 'core',
      defaultWeight: 2,
    ),
    CheckDefinition(
      id: 'critical',
      title: 'Critical',
      category: 'release',
      defaultWeight: 4,
      critical: true,
    ),
  ];

  test('pass earns full weight and warning earns half', () {
    final report = calculateReport(
      definitions: definitions,
      results: const [
        CheckResult(checkId: 'pass', status: CheckStatus.pass, summary: 'ok'),
        CheckResult(
          checkId: 'warning',
          status: CheckStatus.warning,
          summary: 'review',
        ),
        CheckResult(
          checkId: 'critical',
          status: CheckStatus.pass,
          summary: 'ok',
        ),
      ],
      threshold: 90,
    );

    expect(report.score, 90);
    expect(report.ready, isTrue);
    expect(report.categoryScores['core'], closeTo(83.333, 0.01));
  });

  test('skipped checks leave the denominator', () {
    final report = calculateReport(
      definitions: definitions,
      results: const [
        CheckResult(checkId: 'pass', status: CheckStatus.pass, summary: 'ok'),
        CheckResult(
          checkId: 'warning',
          status: CheckStatus.skipped,
          summary: 'not applicable',
        ),
        CheckResult(
          checkId: 'critical',
          status: CheckStatus.pass,
          summary: 'ok',
        ),
      ],
      threshold: 90,
    );

    expect(report.score, 100);
  });

  test('critical failure caps a high score', () {
    final report = calculateReport(
      definitions: definitions,
      weightOverrides: const {'critical': 0.1},
      results: const [
        CheckResult(checkId: 'pass', status: CheckStatus.pass, summary: 'ok'),
        CheckResult(
          checkId: 'warning',
          status: CheckStatus.pass,
          summary: 'ok',
        ),
        CheckResult(
          checkId: 'critical',
          status: CheckStatus.fail,
          summary: 'broken',
        ),
      ],
      threshold: 90,
    );

    expect(report.score, greaterThan(98));
    expect(report.ready, isFalse);
    expect(report.hasCriticalFailure, isTrue);
  });

  test('a missing declared result is reported as a failure', () {
    final report = calculateReport(
      definitions: definitions,
      results: const [],
      threshold: 90,
    );

    expect(report.ready, isFalse);
    expect(report.results, hasLength(definitions.length));
    expect(report.results, everyElement(hasStatus(CheckStatus.fail)));
  });
}

Matcher hasStatus(CheckStatus status) =>
    isA<CheckResult>().having((result) => result.status, 'status', status);
