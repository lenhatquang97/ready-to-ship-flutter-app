final class DoctorTuiTheme {
  const DoctorTuiTheme({this.useColor = true, this.useGlyphs = true});

  final bool useColor;
  final bool useGlyphs;

  String strong(String value) => useColor ? '\x1B[1m$value\x1B[0m' : value;
  String accent(String value) => _color(value, 220);
  String danger(String value) => _color(value, 196);
  String success(String value) => _color(value, 42);
  String muted(String value) => _color(value, 245);

  String get sparkle => useGlyphs ? '✦' : '*';
  String get selected => useGlyphs ? '❯' : '>';
  String get failure => useGlyphs ? '●' : 'x';
  String get warning => useGlyphs ? '▲' : '!';
  String get manual => useGlyphs ? '◆' : '?';
  String get passed => useGlyphs ? '✓' : '+';
  String get skipped => useGlyphs ? '–' : '-';
  String get horizontal => useGlyphs ? '─' : '-';
  String get brandMark => useGlyphs ? '◇' : '*';
  String get ellipsis => useGlyphs ? '…' : '...';
  String get separator => useGlyphs ? ' · ' : ' | ';
  String get navigationKeys => useGlyphs ? '↑↓/jk' : 'up/down/jk';

  String quote(String value) => useGlyphs ? '“$value”' : '"$value"';

  String get helpNavigationHint =>
      '  $navigationKeys move   enter expand   f filter   / search';

  String get compactFooterHint =>
      'jk move$separator'
      'enter expand$separator'
      '? help$separator'
      'q quit';

  String get fullFooterHint =>
      '$navigationKeys move$separator'
      'enter expand$separator'
      'f filter'
      '$separator/ search$separator'
      'y copy$separator'
      'r rerun'
      '$separator? help$separator'
      'q quit';

  String _color(String value, int color) =>
      useColor ? '\x1B[38;5;${color}m$value\x1B[0m' : value;
}
