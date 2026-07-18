import 'package:ready_to_ship_core/ready_to_ship_core.dart';
import 'package:ready_to_ship_flutter_app/ready_to_ship_flutter_app.dart';
import 'package:ready_to_ship_plugin_sdk/ready_to_ship_plugin_sdk.dart';
import 'package:test/test.dart';

void main() {
  const report = DoctorReport(
    score: 82,
    threshold: 90,
    ready: false,
    hasCriticalFailure: true,
    categoryScores: {'flutter': 100, 'android': 50},
    results: [
      CheckResult(
        checkId: 'android.signing',
        status: CheckStatus.fail,
        summary: 'Release uses debug signing.',
        remediation: 'Configure a protected upload key.',
      ),
      CheckResult(
        checkId: 'ios.privacy',
        status: CheckStatus.warning,
        summary: 'Review privacy descriptions.',
      ),
    ],
  );

  test('renders branded, focused, responsive no-color frame', () {
    final frame = renderDoctorFrame(
      DoctorTuiState(
        session: DoctorSession(
          results: report.results,
          expandedCheckIds: {'android.signing'},
        ),
        report: report,
        width: 80,
        height: 24,
      ),
      const DoctorTuiTheme(useColor: false),
    );

    expect(frame, contains('◇ READY TO SHIP'));
    expect(frame, contains('82.0%'));
    expect(frame, contains('❯ android.signing'));
    expect(frame, contains('Configure a protected upload key.'));
    expect(frame, contains('↑↓/jk move'));
    expect(frame, isNot(contains('\x1B[')));
    expect(frame.split('\n').every((line) => line.length <= 80), isTrue);
  });

  test('yellow theme emits 256-color accent and compact frame', () {
    final frame = renderDoctorFrame(
      DoctorTuiState(
        session: DoctorSession(results: report.results),
        report: report,
        width: 40,
        height: 16,
      ),
      const DoctorTuiTheme(useColor: true),
    );

    expect(frame, contains('\x1B[38;5;220m'));
    expect(visibleWidth(frame.split('\n').first), lessThanOrEqualTo(40));
  });

  test('renders an ASCII-only frame when glyphs are disabled', () {
    final frame = renderDoctorFrame(
      DoctorTuiState(
        session: DoctorSession(
          results: report.results,
          expandedCheckIds: {'android.signing'},
        ),
        report: report,
        width: 80,
        height: 24,
      ),
      const DoctorTuiTheme(useColor: false, useGlyphs: false),
    );

    expect(frame.runes.every((rune) => rune <= 0x7f), isTrue);
  });

  test('keeps the focused finding and keyboard footer inside the viewport', () {
    final findings = List.generate(
      20,
      (index) => CheckResult(
        checkId: 'check.$index',
        status: CheckStatus.warning,
        summary: 'Finding $index',
      ),
    );
    final frame = renderDoctorFrame(
      DoctorTuiState(
        session: DoctorSession(results: findings, selectedIndex: 19),
        width: 60,
        height: 12,
      ),
      const DoctorTuiTheme(useColor: false),
    );

    expect(frame, contains('❯ check.19'));
    expect(frame, contains('↑↓/jk move'));
    expect(frame.split('\n'), hasLength(12));
  });
}
