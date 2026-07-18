import 'package:ready_to_ship_core/ready_to_ship_core.dart';
import 'package:ready_to_ship_plugin_sdk/ready_to_ship_plugin_sdk.dart';
import 'package:test/test.dart';

void main() {
  const results = [
    CheckResult(
      checkId: 'core.pass',
      status: CheckStatus.pass,
      summary: 'Good',
    ),
    CheckResult(
      checkId: 'android.signing',
      status: CheckStatus.fail,
      summary: 'Debug signing',
    ),
    CheckResult(
      checkId: 'android.permissions',
      status: CheckStatus.warning,
      summary: 'Review privacy',
    ),
    CheckResult(
      checkId: 'manual.store',
      status: CheckStatus.manual,
      summary: 'Add screenshots',
    ),
  ];

  test('selection is clamped to visible findings', () {
    var session = const DoctorSession(results: results);
    for (var i = 0; i < 20; i++) {
      session = session.reduce(const MoveSelectionIntent(1));
    }
    expect(session.selectedFinding?.checkId, 'core.pass');

    session = session.reduce(const SetFilterIntent(FindingFilter.blockers));
    expect(session.visibleFindings.single.checkId, 'android.signing');
    expect(session.selectedIndex, 0);
  });

  test('filter and search compose case-insensitively', () {
    final session = const DoctorSession(results: results)
        .reduce(const SetFilterIntent(FindingFilter.warnings))
        .reduce(const SetQueryIntent('PRIVACY'));

    expect(session.visibleFindings.single.checkId, 'android.permissions');
  });

  test('groups severity while preserving arrival order within a group', () {
    final visible = const DoctorSession(
      results: [
        CheckResult(
          checkId: 'pass.1',
          status: CheckStatus.pass,
          summary: 'Pass',
        ),
        CheckResult(
          checkId: 'warn.1',
          status: CheckStatus.warning,
          summary: 'Warn 1',
        ),
        CheckResult(
          checkId: 'fail.1',
          status: CheckStatus.fail,
          summary: 'Fail',
        ),
        CheckResult(
          checkId: 'warn.2',
          status: CheckStatus.warning,
          summary: 'Warn 2',
        ),
        CheckResult(
          checkId: 'manual.1',
          status: CheckStatus.manual,
          summary: 'Manual',
        ),
        CheckResult(
          checkId: 'skip.1',
          status: CheckStatus.skipped,
          summary: 'Skip',
        ),
      ],
    ).visibleFindings;

    expect(visible.map((result) => result.checkId), [
      'fail.1',
      'warn.1',
      'warn.2',
      'manual.1',
      'pass.1',
      'skip.1',
    ]);
  });

  test('keeps selection on the same check when new results arrive', () {
    final session = const DoctorSession(results: results, selectedIndex: 1)
        .reduce(
          const ReplaceResultsIntent([
            ...results,
            CheckResult(
              checkId: 'android.new_failure',
              status: CheckStatus.fail,
              summary: 'New failure',
            ),
          ], running: true),
        );

    expect(session.selectedFinding?.checkId, 'android.permissions');
  });

  test('toggle expansion uses stable check ids', () {
    var session = const DoctorSession(results: results);
    session = session.reduce(const ToggleSelectedIntent());
    expect(session.expandedCheckIds, {'android.signing'});
    session = session.reduce(const ToggleSelectedIntent());
    expect(session.expandedCheckIds, isEmpty);
  });

  test('sets selected expansion explicitly', () {
    var session = const DoctorSession(results: results);
    session = session.reduce(const SetSelectedExpansionIntent(true));
    expect(session.expandedCheckIds, {'android.signing'});
    session = session.reduce(const SetSelectedExpansionIntent(false));
    expect(session.expandedCheckIds, isEmpty);
  });

  test('rerun resets results while retaining filter and query', () {
    final session = const DoctorSession(
      results: results,
      filter: FindingFilter.manual,
      query: 'store',
    ).reduce(const BeginRerunIntent());

    expect(session.results, isEmpty);
    expect(session.running, isTrue);
    expect(session.filter, FindingFilter.manual);
    expect(session.query, 'store');
  });
}
