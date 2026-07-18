import 'package:characters/characters.dart';

final _sgrPattern = RegExp(r'\x1B\[[0-9;:]*m');

/// Removes terminal control sequences and control characters from untrusted
/// text while keeping its printable content on one logical line.
String sanitizeTerminalText(String value) => _sanitize(value, allowSgr: false);

/// Sanitizes a fully rendered terminal line, preserving only SGR styling.
String sanitizeStyledTerminalText(String value) =>
    _sanitize(value, allowSgr: true);

String stripAnsi(String value) => value.replaceAll(_sgrPattern, '');

int visibleWidth(String value) => _plainTerminalText(
  value,
).characters.fold(0, (width, character) => width + _characterWidth(character));

String clipVisible(String value, int width, {String ellipsis = '…'}) {
  final plain = _plainTerminalText(value);
  if (width <= 0) return '';
  if (visibleWidth(plain) <= width) return plain;

  final safeEllipsis = _plainTerminalText(ellipsis);
  final ellipsisWidth = visibleWidth(safeEllipsis);
  if (ellipsisWidth >= width) return _takeCells(safeEllipsis, width);

  return '${_takeCells(plain, width - ellipsisWidth)}$safeEllipsis';
}

String _plainTerminalText(String value) =>
    stripAnsi(sanitizeStyledTerminalText(value));

List<String> wrapText(String value, int width) {
  final safe = sanitizeTerminalText(value);
  if (width <= 0 || safe.trim().isEmpty) return const [];

  final lines = <String>[];
  var line = '';
  for (final token in safe.trim().split(RegExp(r'\s+'))) {
    final clippedToken = clipVisible(token, width);
    if (line.isEmpty) {
      line = clippedToken;
      continue;
    }

    if (visibleWidth(line) + 1 + visibleWidth(clippedToken) <= width) {
      line = '$line $clippedToken';
    } else {
      lines.add(line);
      line = clippedToken;
    }
  }
  if (line.isNotEmpty) lines.add(line);
  return lines;
}

String _sanitize(String value, {required bool allowSgr}) {
  final input = value.runes.toList(growable: false);
  final output = <int>[];
  var index = 0;
  while (index < input.length) {
    final rune = input[index];
    if (rune == 0x1b) {
      index = _consumeEscape(input, index, output, allowSgr: allowSgr);
      continue;
    }
    if (rune == 0x9b) {
      index = _consumeCsi(input, index + 1, output, allowSgr: false);
      continue;
    }
    if (rune == 0x90 ||
        rune == 0x98 ||
        rune == 0x9d ||
        rune == 0x9e ||
        rune == 0x9f) {
      index = _consumeControlString(input, index + 1);
      continue;
    }
    if (rune == 0x0a ||
        rune == 0x0d ||
        rune == 0x09 ||
        rune == 0x0b ||
        rune == 0x0c ||
        rune == 0x2028 ||
        rune == 0x2029) {
      if (output.isNotEmpty && output.last != 0x20) output.add(0x20);
      index++;
      continue;
    }
    if (rune < 0x20 || rune == 0x7f || (rune >= 0x80 && rune <= 0x9f)) {
      index++;
      continue;
    }
    output.add(rune);
    index++;
  }
  return String.fromCharCodes(output);
}

int _consumeEscape(
  List<int> input,
  int escapeIndex,
  List<int> output, {
  required bool allowSgr,
}) {
  if (escapeIndex + 1 >= input.length) return input.length;
  final next = input[escapeIndex + 1];
  if (next == 0x5b) {
    return _consumeCsi(input, escapeIndex + 2, output, allowSgr: allowSgr);
  }
  if (next == 0x5d ||
      next == 0x50 ||
      next == 0x58 ||
      next == 0x5e ||
      next == 0x5f) {
    return _consumeControlString(input, escapeIndex + 2);
  }

  var index = escapeIndex + 1;
  while (index < input.length && input[index] >= 0x20 && input[index] <= 0x2f) {
    index++;
  }
  return index < input.length ? index + 1 : input.length;
}

int _consumeCsi(
  List<int> input,
  int contentStart,
  List<int> output, {
  required bool allowSgr,
}) {
  var index = contentStart;
  while (index < input.length) {
    final rune = input[index];
    if (rune >= 0x40 && rune <= 0x7e) {
      final parameters = input.sublist(contentStart, index);
      final safeParameters = parameters.every(
        (value) =>
            (value >= 0x30 && value <= 0x39) || value == 0x3b || value == 0x3a,
      );
      if (allowSgr && rune == 0x6d && safeParameters) {
        output.addAll([0x1b, 0x5b, ...parameters, rune]);
      }
      return index + 1;
    }
    index++;
  }
  return input.length;
}

int _consumeControlString(List<int> input, int contentStart) {
  var index = contentStart;
  while (index < input.length) {
    if (input[index] == 0x07 || input[index] == 0x9c) return index + 1;
    if (input[index] == 0x1b &&
        index + 1 < input.length &&
        input[index + 1] == 0x5c) {
      return index + 2;
    }
    index++;
  }
  return input.length;
}

String _takeCells(String value, int width) {
  if (width <= 0) return '';
  final output = StringBuffer();
  var used = 0;
  for (final character in value.characters) {
    final characterWidth = _characterWidth(character);
    if (used + characterWidth > width) break;
    output.write(character);
    used += characterWidth;
  }
  return output.toString();
}

int _characterWidth(String character) {
  final runes = character.runes.toList(growable: false);
  if (runes.every(_isZeroWidth)) return 0;
  if (runes.any(_isWide) ||
      runes.contains(0xfe0f) ||
      runes.contains(0x20e3) ||
      runes.where(_isRegionalIndicator).length >= 2) {
    return 2;
  }
  return 1;
}

bool _isZeroWidth(int rune) =>
    rune == 0x200c ||
    rune == 0x200d ||
    (rune >= 0x0300 && rune <= 0x036f) ||
    (rune >= 0x0483 && rune <= 0x0489) ||
    (rune >= 0x0591 && rune <= 0x05bd) ||
    (rune >= 0x05bf && rune <= 0x05c7) ||
    (rune >= 0x0610 && rune <= 0x061a) ||
    (rune >= 0x064b && rune <= 0x065f) ||
    (rune >= 0x0670 && rune <= 0x0670) ||
    (rune >= 0x06d6 && rune <= 0x06ed) ||
    (rune >= 0x1ab0 && rune <= 0x1aff) ||
    (rune >= 0x1dc0 && rune <= 0x1dff) ||
    (rune >= 0x20d0 && rune <= 0x20ff) ||
    (rune >= 0xfe00 && rune <= 0xfe0f) ||
    (rune >= 0xfe20 && rune <= 0xfe2f) ||
    (rune >= 0xe0100 && rune <= 0xe01ef);

bool _isWide(int rune) =>
    (rune >= 0x1100 && rune <= 0x115f) ||
    rune == 0x2329 ||
    rune == 0x232a ||
    (rune >= 0x2e80 && rune <= 0xa4cf && rune != 0x303f) ||
    (rune >= 0xac00 && rune <= 0xd7a3) ||
    (rune >= 0xf900 && rune <= 0xfaff) ||
    (rune >= 0xfe10 && rune <= 0xfe19) ||
    (rune >= 0xfe30 && rune <= 0xfe6f) ||
    (rune >= 0xff00 && rune <= 0xff60) ||
    (rune >= 0xffe0 && rune <= 0xffe6) ||
    (rune >= 0x1f000 && rune <= 0x1faff) ||
    (rune >= 0x20000 && rune <= 0x3fffd);

bool _isRegionalIndicator(int rune) => rune >= 0x1f1e6 && rune <= 0x1f1ff;
