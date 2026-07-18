import 'dart:convert';

import 'package:ready_to_ship_flutter_app/ready_to_ship_flutter_app.dart';
import 'package:ready_to_ship_plugin_sdk/ready_to_ship_plugin_sdk.dart';
import 'package:test/test.dart';

void main() {
  const report = DoctorReport(
    score: 92.5,
    threshold: 90,
    ready: true,
    hasCriticalFailure: false,
    categoryScores: {'core': 92.5},
    results: [
      CheckResult(
        checkId: 'core.test',
        status: CheckStatus.warning,
        summary: 'One warning',
        remediation: 'Review it.',
      ),
    ],
  );

  test('JSON output is schema-versioned and machine readable', () {
    final decoded =
        jsonDecode(renderJsonReport(report)) as Map<String, Object?>;

    expect(decoded['schemaVersion'], reportSchemaVersion);
    expect(decoded['ready'], isTrue);
    expect(decoded['score'], 92.5);
    expect(
      decoded.keys,
      containsAll([
        'schemaVersion',
        'score',
        'threshold',
        'ready',
        'hasCriticalFailure',
        'categoryScores',
        'results',
        'diagnostics',
      ]),
    );
  });

  test('text output includes verdict, score, and remediation', () {
    final output = renderTextReport(report, useColor: false);

    expect(output, contains('READY'));
    expect(output, contains('92.5%'));
    expect(output, contains('Review it.'));
  });
}
