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

  test('plain output removes plugin-controlled terminal injection', () {
    const hostile = DoctorReport(
      score: 0,
      threshold: 90,
      ready: false,
      hasCriticalFailure: true,
      categoryScores: {'bad\ncategory\x1B[2J': 0},
      results: [
        CheckResult(
          checkId: 'bad\x1B]0;owned\x07.id',
          status: CheckStatus.fail,
          summary: 'summary\n[PASS] forged\x00\x9B1A',
          remediation: 'fix\r\nmove\x1B[10A',
        ),
      ],
      diagnostics: ['diagnostic\x1B]8;;https://evil\x07link\x1B]8;;\x07\nnext'],
    );

    final output = renderTextReport(hostile, useColor: true);

    expect(output, isNot(contains('\x1B]')));
    expect(output, isNot(contains('\x1B[2J')));
    expect(output, isNot(contains('\x1B[10A')));
    expect(output, isNot(contains('\x9B')));
    expect(output, contains('bad category'));
    expect(output, contains('summary [PASS] forged'));
    expect(output, contains('diagnosticlink next'));
    expect(
      output
          .split('\n')
          .every((line) => sanitizeStyledTerminalText(line) == line),
      isTrue,
    );
  });

  test('JSON preserves hostile strings as valid structured data', () {
    const hostileSummary = 'summary\n\x1B[2J\x1B]0;title\x07';
    const hostile = DoctorReport(
      score: 0,
      threshold: 90,
      ready: false,
      hasCriticalFailure: true,
      categoryScores: {},
      results: [
        CheckResult(
          checkId: 'hostile',
          status: CheckStatus.fail,
          summary: hostileSummary,
        ),
      ],
    );

    final decoded =
        jsonDecode(renderJsonReport(hostile)) as Map<String, Object?>;
    final results = decoded['results']! as List<Object?>;
    final result = results.single! as Map<String, Object?>;

    expect(result['summary'], hostileSummary);
  });
}
