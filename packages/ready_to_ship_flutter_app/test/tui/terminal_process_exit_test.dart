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
    final output = StringBuffer();
    final rendered = Completer<void>();
    final stdoutSubscription = process.stdout
        .transform(const SystemEncoding().decoder)
        .listen((chunk) {
          output.write(chunk);
          if (!rendered.isCompleted &&
              output.toString().contains('READY TO SHIP')) {
            rendered.complete();
          }
        });
    final stderrFuture = process.stderr
        .transform(const SystemEncoding().decoder)
        .join();
    addTearDown(() {
      process.kill();
      return stdoutSubscription.cancel();
    });

    await rendered.future.timeout(const Duration(seconds: 3));
    process.stdin.write('q');
    await process.stdin.flush();

    final code = await process.exitCode.timeout(const Duration(seconds: 3));
    expect(code, 0, reason: await stderrFuture);
  });
}
