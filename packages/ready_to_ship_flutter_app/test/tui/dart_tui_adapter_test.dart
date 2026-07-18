import 'package:dart_tui/dart_tui.dart';
import 'package:ready_to_ship_core/ready_to_ship_core.dart';
import 'package:ready_to_ship_flutter_app/src/presentation/tui/dart_tui_app.dart';
import 'package:ready_to_ship_flutter_app/ready_to_ship_flutter_app.dart';
import 'package:ready_to_ship_plugin_sdk/ready_to_ship_plugin_sdk.dart';
import 'package:test/test.dart';

void main() {
  const finding = CheckResult(
    checkId: 'android.signing',
    status: CheckStatus.fail,
    summary: 'Debug signing',
  );

  DoctorTuiTeaModel model({Future<void> Function()? rerun}) =>
      DoctorTuiTeaModel(
        state: DoctorTuiState(session: const DoctorSession(results: [finding])),
        theme: const DoctorTuiTheme(useColor: false),
        onRerun: rerun ?? () async {},
        onCancel: () async {},
      );

  test('converts dart_tui keys into doctor actions', () {
    final (next, _) = model().update(
      KeyPressMsg(const TeaKey(code: KeyCode.rune, text: '?')),
    );

    expect((next as DoctorTuiTeaModel).state.showHelp, isTrue);
  });

  test('doctor events update running and completed state', () {
    final running =
        model()
                .update(
                  const DoctorRunEventMsg(DoctorRunStarted(['flutter_core'])),
                )
                .$1
            as DoctorTuiTeaModel;
    expect(running.state.session.running, isTrue);

    const report = DoctorReport(
      score: 50,
      threshold: 90,
      ready: false,
      hasCriticalFailure: true,
      categoryScores: {},
      results: [finding],
    );
    final completed =
        running.update(const DoctorRunEventMsg(DoctorRunCompleted(report))).$1
            as DoctorTuiTeaModel;

    expect(completed.state.report, same(report));
    expect(completed.state.session.running, isFalse);
  });

  test('adapter exposes progressive plugin state', () {
    final started =
        model()
                .update(
                  const DoctorRunEventMsg(
                    DoctorRunStarted(['flutter_core', 'android_release']),
                  ),
                )
                .$1
            as DoctorTuiTeaModel;
    final completed =
        started
                .update(
                  const DoctorRunEventMsg(
                    PluginRunCompleted('flutter_core', [finding]),
                  ),
                )
                .$1
            as DoctorTuiTeaModel;

    expect(completed.state.progress.finished, 1);
    expect(completed.state.report, isNull);
  });

  test('adapter exposes run errors without discarding diagnostics', () {
    final errored =
        model().update(const DoctorRunErrorMsg('plugin process crashed')).$1
            as DoctorTuiTeaModel;

    expect(errored.state.phase, DoctorTuiPhase.error);
    expect(errored.state.report, isNull);
    expect(errored.state.executionDiagnostics, ['plugin process crashed']);
  });

  test('rerun invokes application callback and ctrl-c exits 130', () async {
    var reruns = 0;
    final rerunUpdate = model(
      rerun: () async => reruns++,
    ).update(KeyPressMsg(const TeaKey(code: KeyCode.rune, text: 'r')));
    await rerunUpdate.$2?.call();
    expect(reruns, 1);

    final interrupted =
        (rerunUpdate.$1 as DoctorTuiTeaModel)
                .update(
                  KeyPressMsg(
                    const TeaKey(
                      code: KeyCode.rune,
                      text: 'c',
                      modifiers: {KeyMod.ctrl},
                    ),
                  ),
                )
                .$1
            as DoctorTuiTeaModel;
    expect(interrupted.outcome, 130);
  });

  test('copy emits dart_tui clipboard command', () async {
    final update = model().update(
      KeyPressMsg(const TeaKey(code: KeyCode.rune, text: 'y')),
    );
    expect(await update.$2?.call(), isA<SetClipboardMsg>());
  });
}
