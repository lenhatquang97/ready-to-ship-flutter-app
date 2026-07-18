final class DoctorTuiTheme {
  const DoctorTuiTheme({this.useColor = true, this.useGlyphs = true});

  final bool useColor;
  final bool useGlyphs;

  String accent(String value) => _color(value, 220);
  String danger(String value) => _color(value, 196);
  String success(String value) => _color(value, 42);
  String muted(String value) => _color(value, 245);

  String _color(String value, int color) =>
      useColor ? '\x1B[38;5;${color}m$value\x1B[0m' : value;
}
