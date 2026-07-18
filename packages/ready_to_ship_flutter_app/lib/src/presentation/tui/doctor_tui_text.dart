final _ansiPattern = RegExp(r'\x1B\[[0-9;]*m');

String stripAnsi(String value) => value.replaceAll(_ansiPattern, '');

int visibleWidth(String value) => stripAnsi(value).length;

String clipVisible(String value, int width, {String ellipsis = '…'}) {
  final plain = stripAnsi(value);
  if (width <= 0) return '';
  if (plain.length <= width) return plain;
  if (ellipsis.length >= width) return ellipsis.substring(0, width);
  return '${plain.substring(0, width - ellipsis.length)}$ellipsis';
}

List<String> wrapText(String value, int width) {
  if (width <= 0 || value.trim().isEmpty) return const [];

  final lines = <String>[];
  var line = '';
  for (final token in value.trim().split(RegExp(r'\s+'))) {
    final clippedToken = clipVisible(token, width);
    if (line.isEmpty) {
      line = clippedToken;
      continue;
    }

    if (line.length + 1 + clippedToken.length <= width) {
      line = '$line $clippedToken';
    } else {
      lines.add(line);
      line = clippedToken;
    }
  }
  if (line.isNotEmpty) lines.add(line);
  return lines;
}
