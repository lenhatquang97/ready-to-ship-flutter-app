import 'dart:async';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  test('interactive app releases stdin and exits after q', () async {
    final fixture = p.absolute(
      'packages/ready_to_ship_flutter_app/test/fixtures/dart_tui_exit_fixture.dart',
    );
    final process = await Process.start(Platform.resolvedExecutable, [fixture]);
    final stdoutFuture = process.stdout
        .transform(const SystemEncoding().decoder)
        .join();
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
      return stderrSubscription.cancel();
    });

    await inputReady.future.timeout(const Duration(seconds: 3));
    process.stdin.write('q');
    await process.stdin.flush();

    final code = await process.exitCode.timeout(const Duration(seconds: 3));
    final stdout = await stdoutFuture;
    final stderrOutput = await stderrDone.future;
    expect(code, 0, reason: stderrOutput);
    expect(stdout, contains('Ready to Ship'));
    expect(stdout, contains('\x1b[?25h'));
    expect(stdout, contains('\x1b[?1049l'));
    expect(stderrOutput.trim(), 'dart_tui_exit_fixture: input ready');
  });
}
