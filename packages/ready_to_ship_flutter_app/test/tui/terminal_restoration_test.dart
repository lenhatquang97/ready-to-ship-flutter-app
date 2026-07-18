import 'package:ready_to_ship_flutter_app/src/infrastructure/terminal_runtime.dart';
import 'package:test/test.dart';

void main() {
  test('restores terminal resources after an injected exception', () async {
    final calls = <String>[];
    final runtime = TerminalRuntime(
      enter: () async => calls.add('enter'),
      restore: () async => calls.add('restore'),
    );

    await expectLater(
      runtime.runGuarded<void>(() => throw StateError('boom')),
      throwsStateError,
    );
    expect(calls, ['enter', 'restore']);
  });
}
