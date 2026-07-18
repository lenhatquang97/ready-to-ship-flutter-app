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

  test('measures ANSI and wraps plain text within width', () {
    const colored = '\x1B[38;5;220mReady\x1B[0m';
    expect(visibleWidth(colored), 5);
    expect(stripAnsi(colored), 'Ready');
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
