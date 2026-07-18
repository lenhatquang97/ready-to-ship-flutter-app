import 'dart:async';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:test/test.dart';

const _processTimeout = Duration(seconds: 10);

void main() {
  test('interactive app releases stdin and exits after q', () async {
    final fixture = p.absolute(
      'packages/ready_to_ship_flutter_app/test/fixtures/dart_tui_exit_fixture.dart',
    );
    final process = await Process.start(Platform.resolvedExecutable, [fixture]);
    final stdout = StringBuffer();
    final rendered = Completer<void>();
    final stdoutDone = Completer<String>();
    final stdoutSubscription = process.stdout
        .transform(const SystemEncoding().decoder)
        .listen((chunk) {
          stdout.write(chunk);
          if (!rendered.isCompleted &&
              stdout.toString().contains('Ready to Ship')) {
            rendered.complete();
          }
        }, onDone: () => stdoutDone.complete(stdout.toString()));
    final stderr = StringBuffer();
    final inputReady = Completer<void>();
    final stderrDone = Completer<String>();
    final stderrSubscription = process.stderr
        .transform(const SystemEncoding().decoder)
        .listen((chunk) {
          stderr.write(chunk);
          if (!inputReady.isCompleted &&
              stderr.toString().contains(
                'dart_tui_exit_fixture: input ready',
              )) {
            inputReady.complete();
          }
        }, onDone: () => stderrDone.complete(stderr.toString()));
    addTearDown(() {
      process.kill();
      return Future.wait([
        stdoutSubscription.cancel(),
        stderrSubscription.cancel(),
      ]);
    });

    await Future.wait([
      inputReady.future,
      rendered.future,
    ]).timeout(_processTimeout);
    process.stdin.write('q');
    await process.stdin.flush();

    final code = await process.exitCode.timeout(_processTimeout);
    final stdoutOutput = await stdoutDone.future;
    final stderrOutput = await stderrDone.future;
    expect(code, 0, reason: stderrOutput);
    expect(stdoutOutput, contains('Ready to Ship'));
    expect(stdoutOutput, contains('\x1b[?25h'));
    expect(stdoutOutput, contains('\x1b[?1049l'));
    expect(stderrOutput.trim(), 'dart_tui_exit_fixture: input ready');
  });
}
