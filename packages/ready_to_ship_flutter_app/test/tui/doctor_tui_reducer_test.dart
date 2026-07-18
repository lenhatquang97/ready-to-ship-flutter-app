import 'package:ready_to_ship_core/ready_to_ship_core.dart';
import 'package:ready_to_ship_flutter_app/ready_to_ship_flutter_app.dart';
import 'package:ready_to_ship_plugin_sdk/ready_to_ship_plugin_sdk.dart';
import 'package:test/test.dart';

void main() {
  const results = [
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
  ];

  test('keyboard navigation and expansion reduce pure state', () {
    var state = DoctorTuiState(session: const DoctorSession(results: results));
    state = reduceDoctorTui(state, mapDoctorKey('j', state));
    expect(state.session.selectedFinding?.checkId, 'android.permissions');
    state = reduceDoctorTui(state, mapDoctorKey('enter', state));
    expect(state.session.expandedCheckIds, {'android.permissions'});
  });

  test('right and left set expansion while space toggles it', () {
    var state = DoctorTuiState(session: const DoctorSession(results: results));
    state = reduceDoctorTui(state, mapDoctorKey('right', state));
    expect(state.session.expandedCheckIds, {'android.signing'});
    state = reduceDoctorTui(state, mapDoctorKey('right', state));
    expect(state.session.expandedCheckIds, {'android.signing'});
    state = reduceDoctorTui(state, mapDoctorKey('left', state));
    expect(state.session.expandedCheckIds, isEmpty);
    state = reduceDoctorTui(state, mapDoctorKey('left', state));
    expect(state.session.expandedCheckIds, isEmpty);
    state = reduceDoctorTui(state, mapDoctorKey('space', state));
    expect(state.session.expandedCheckIds, {'android.signing'});
    state = reduceDoctorTui(state, mapDoctorKey('space', state));
    expect(state.session.expandedCheckIds, isEmpty);
  });

  test('filter cycles and search accepts typed text', () {
    var state = DoctorTuiState(session: const DoctorSession(results: results));
    state = reduceDoctorTui(state, mapDoctorKey('f', state));
    expect(state.session.filter, FindingFilter.blockers);
    state = reduceDoctorTui(state, mapDoctorKey('/', state));
    state = reduceDoctorTui(state, mapDoctorKey('p', state));
    state = reduceDoctorTui(state, mapDoctorKey('enter', state));
    expect(state.searching, isFalse);
    expect(state.session.query, 'p');
  });

  test('copy, rerun, help, resize, and quit set explicit intents', () {
    var state = DoctorTuiState(session: const DoctorSession(results: results));
    state = reduceDoctorTui(state, mapDoctorKey('y', state));
    expect(state.copyRequested, isTrue);
    state = reduceDoctorTui(state, mapDoctorKey('r', state));
    expect(state.rerunRequested, isTrue);
    state = reduceDoctorTui(state, mapDoctorKey('?', state));
    expect(state.showHelp, isTrue);
    state = reduceDoctorTui(state, const ResizeTuiAction(40, 16));
    expect((state.width, state.height), (40, 16));
    state = reduceDoctorTui(state, mapDoctorKey('q', state));
    expect(state.showCancelConfirmation, isTrue);
    state = reduceDoctorTui(state, mapDoctorKey('y', state));
    expect(state.cancelRequested, isTrue);
    expect(state.quitRequested, isTrue);
  });

  test('declining cancellation returns to the active doctor run', () {
    var state = DoctorTuiState(
      session: DoctorSession(results: results, running: true),
      phase: DoctorTuiPhase.running,
    );
    state = reduceDoctorTui(state, mapDoctorKey('q', state));
    expect(state.showCancelConfirmation, isTrue);

    state = reduceDoctorTui(state, mapDoctorKey('n', state));
    expect(state.showCancelConfirmation, isFalse);
    expect(state.quitRequested, isFalse);
  });

  test('escape quits a completed report', () {
    var state = DoctorTuiState(session: const DoctorSession(results: results));

    state = reduceDoctorTui(state, mapDoctorKey('escape', state));

    expect(state.quitRequested, isTrue);
    expect(state.showCancelConfirmation, isFalse);
  });

  test('escape requests cancellation confirmation during an active run', () {
    var state = DoctorTuiState(
      session: const DoctorSession(results: results, running: true),
      phase: DoctorTuiPhase.running,
    );

    state = reduceDoctorTui(state, mapDoctorKey('escape', state));

    expect(state.quitRequested, isFalse);
    expect(state.showCancelConfirmation, isTrue);
  });

  test('escape still cancels search and dismisses cancellation', () {
    var searching = DoctorTuiState(
      session: const DoctorSession(results: results),
      searching: true,
      searchBuffer: 'android',
    );
    searching = reduceDoctorTui(searching, mapDoctorKey('escape', searching));
    expect(searching.searching, isFalse);
    expect(searching.quitRequested, isFalse);

    var confirming = DoctorTuiState(
      session: const DoctorSession(results: results, running: true),
      phase: DoctorTuiPhase.running,
      showCancelConfirmation: true,
    );
    confirming = reduceDoctorTui(
      confirming,
      mapDoctorKey('escape', confirming),
    );
    expect(confirming.showCancelConfirmation, isFalse);
    expect(confirming.quitRequested, isFalse);
  });
}
