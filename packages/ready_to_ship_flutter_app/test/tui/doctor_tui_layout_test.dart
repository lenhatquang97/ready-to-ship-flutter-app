import 'package:ready_to_ship_flutter_app/ready_to_ship_flutter_app.dart';
import 'package:test/test.dart';

void main() {
  test('selects deterministic density and caps readable width', () {
    expect(
      DoctorTuiLayout.fromViewport(120, 30).density,
      DoctorTuiDensity.wide,
    );
    expect(
      DoctorTuiLayout.fromViewport(80, 24).density,
      DoctorTuiDensity.standard,
    );
    expect(
      DoctorTuiLayout.fromViewport(50, 18).density,
      DoctorTuiDensity.compact,
    );
    expect(
      DoctorTuiLayout.fromViewport(35, 10).density,
      DoctorTuiDensity.constrained,
    );
    expect(DoctorTuiLayout.fromViewport(140, 30).contentWidth, 96);
  });

  test('clamps viewport bounds and applies density at breakpoints', () {
    final smallest = DoctorTuiLayout.fromViewport(1, 1);
    final largest = DoctorTuiLayout.fromViewport(1000, 1000);

    expect((smallest.viewportWidth, smallest.viewportHeight), (20, 8));
    expect((largest.viewportWidth, largest.viewportHeight), (500, 200));
    expect(largest.contentWidth, 96);
    expect(
      DoctorTuiLayout.fromViewport(39, 12).density,
      DoctorTuiDensity.constrained,
    );
    expect(
      DoctorTuiLayout.fromViewport(40, 12).density,
      DoctorTuiDensity.compact,
    );
    expect(
      DoctorTuiLayout.fromViewport(59, 12).density,
      DoctorTuiDensity.compact,
    );
    expect(
      DoctorTuiLayout.fromViewport(60, 12).density,
      DoctorTuiDensity.standard,
    );
    expect(
      DoctorTuiLayout.fromViewport(99, 12).density,
      DoctorTuiDensity.standard,
    );
    expect(
      DoctorTuiLayout.fromViewport(100, 12).density,
      DoctorTuiDensity.wide,
    );
    expect(
      DoctorTuiLayout.fromViewport(100, 11).density,
      DoctorTuiDensity.constrained,
    );
    expect(
      DoctorTuiLayout.fromViewport(100, 12).density,
      DoctorTuiDensity.wide,
    );
  });

  test('measures ANSI and wraps plain text within width', () {
    const colored = '\x1B[38;5;220mReady\x1B[0m';
    expect(visibleWidth(colored), 5);
    expect(stripAnsi(colored), 'Ready');
    expect(stripAnsi('$colored\nplain'), 'Ready\nplain');
    expect(wrapText('camera and microphone disclosure', 12), [
      'camera and',
      'microphone',
      'disclosure',
    ]);
    expect(
      clipVisible('android.extremely_long_identifier', 12),
      'android.ext…',
    );
  });

  test('clips safely at tiny widths and wraps oversized tokens', () {
    expect(clipVisible('ready', 0), '');
    expect(clipVisible('ready', 1), '…');
    expect(wrapText('supercalifragilistic done', 0), isEmpty);
    expect(wrapText('supercalifragilistic done', 1), ['…', '…']);
    expect(wrapText('supercalifragilistic done', 5), ['supe…', 'done']);
  });

  test('measures combining marks, CJK, and emoji in terminal cells', () {
    expect(visibleWidth('e\u0301'), 1);
    expect(visibleWidth('\u0301'), 0);
    expect(visibleWidth('漢字'), 4);
    expect(visibleWidth('🚀'), 2);
    expect(visibleWidth('👩‍💻'), 2);
  });

  test('clips and wraps on grapheme and terminal-cell boundaries', () {
    expect(clipVisible('A漢BC', 4), 'A漢…');
    expect(clipVisible('e\u0301clair', 2), 'e\u0301…');
    expect(clipVisible('👩‍💻ab', 3), '👩‍💻…');
    expect(wrapText('漢字 alpha 🚀betaz', 6), ['漢字', 'alpha', '🚀bet…']);
    expect(wrapText('e\u0301 e\u0301', 3), ['e\u0301 e\u0301']);
  });

  test('sanitizes terminal controls while preserving only trusted SGR', () {
    const hostile =
        'safe\x1B]8;;https://evil.example\x07link\x1B]8;;\x07'
        '\x1B[2J\x1B[31mred\x1B[0m\nnext\x00\x9B1A';

    expect(sanitizeTerminalText(hostile), 'safelinkred next');
    expect(
      sanitizeStyledTerminalText(hostile),
      'safelink\x1B[31mred\x1B[0m next',
    );
    expect(sanitizeTerminalText('a\u0091b\u009cc'), 'abc');
  });

  test('exposes semantic styles and ASCII-safe glyphs', () {
    const styled = DoctorTuiTheme();
    const plain = DoctorTuiTheme(useColor: false, useGlyphs: false);

    expect(styled.strong('Ready'), '\x1B[1mReady\x1B[0m');
    expect(plain.strong('Ready'), 'Ready');
    expect(plain.sparkle, '*');
    expect(plain.selected, '>');
    expect(plain.failure, 'x');
    expect(plain.warning, '!');
    expect(plain.manual, '?');
    expect(plain.passed, '+');
    expect(plain.skipped, '-');
    expect(plain.horizontal, '-');
  });
}
