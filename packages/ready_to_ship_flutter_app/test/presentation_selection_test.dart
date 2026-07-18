import 'package:ready_to_ship_flutter_app/ready_to_ship_flutter_app.dart';
import 'package:test/test.dart';

void main() {
  const interactive = TerminalCapabilities(
    isInputTty: true,
    isOutputTty: true,
    term: 'xterm-256color',
    noColor: false,
    supportsAnsi: true,
  );

  test('auto selects TUI only for a capable interactive terminal', () {
    expect(
      selectPresentationMode(
        capabilities: interactive,
        format: 'text',
        tuiPreference: null,
      ),
      DoctorPresentationMode.tui,
    );
    expect(
      selectPresentationMode(
        capabilities: const TerminalCapabilities(
          isInputTty: false,
          isOutputTty: true,
          term: 'xterm',
          noColor: false,
          supportsAnsi: true,
        ),
        format: 'text',
        tuiPreference: null,
      ),
      DoctorPresentationMode.text,
    );
  });

  test('JSON always bypasses TUI', () {
    expect(
      selectPresentationMode(
        capabilities: interactive,
        format: 'json',
        tuiPreference: true,
      ),
      DoctorPresentationMode.json,
    );
  });

  test('forced TUI rejects unsupported terminals', () {
    expect(
      () => selectPresentationMode(
        capabilities: const TerminalCapabilities(
          isInputTty: true,
          isOutputTty: true,
          term: 'dumb',
          noColor: false,
          supportsAnsi: false,
        ),
        format: 'text',
        tuiPreference: true,
      ),
      throwsUnsupportedError,
    );
  });

  test('color preference respects NO_COLOR unless explicitly forced', () {
    expect(resolveColor(interactive, ColorPreference.auto), isTrue);
    expect(
      resolveColor(
        const TerminalCapabilities(
          isInputTty: true,
          isOutputTty: true,
          term: 'xterm',
          noColor: true,
          supportsAnsi: true,
        ),
        ColorPreference.auto,
      ),
      isFalse,
    );
    expect(
      resolveColor(
        const TerminalCapabilities(
          isInputTty: false,
          isOutputTty: false,
          term: null,
          noColor: true,
          supportsAnsi: false,
        ),
        ColorPreference.always,
      ),
      isTrue,
    );
  });
}
