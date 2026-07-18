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
      checkId: 'ios.warning',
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
    expect(session.selectedFinding?.checkId, 'manual.store');

    session = session.reduce(const SetFilterIntent(FindingFilter.blockers));
    expect(session.visibleFindings.single.checkId, 'android.signing');
    expect(session.selectedIndex, 0);
  });

  test('filter and search compose case-insensitively', () {
    final session = const DoctorSession(results: results)
        .reduce(const SetFilterIntent(FindingFilter.warnings))
        .reduce(const SetQueryIntent('PRIVACY'));

    expect(session.visibleFindings.single.checkId, 'ios.warning');
  });

  test('toggle expansion uses stable check ids', () {
    var session = const DoctorSession(results: results, selectedIndex: 1);
    session = session.reduce(const ToggleSelectedIntent());
    expect(session.expandedCheckIds, {'android.signing'});
    session = session.reduce(const ToggleSelectedIntent());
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
