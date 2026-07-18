enum DoctorPresentationMode { tui, text, json }

enum ColorPreference { auto, always, never }

final class TerminalCapabilities {
  const TerminalCapabilities({
    required this.isInputTty,
    required this.isOutputTty,
    required this.term,
    required this.noColor,
    required this.supportsAnsi,
  });
  final bool isInputTty;
  final bool isOutputTty;
  final String? term;
  final bool noColor;
  final bool supportsAnsi;

  bool get supportsTui =>
      isInputTty &&
      isOutputTty &&
      supportsAnsi &&
      term?.toLowerCase() != 'dumb';
}

DoctorPresentationMode selectPresentationMode({
  required TerminalCapabilities capabilities,
  required String format,
  required bool? tuiPreference,
}) {
  if (format == 'json') return DoctorPresentationMode.json;
  if (tuiPreference == true && !capabilities.supportsTui) {
    throw UnsupportedError(
      'Interactive TUI requires TTY input/output and an ANSI-capable terminal.',
    );
  }
  if (tuiPreference == false) return DoctorPresentationMode.text;
  return capabilities.supportsTui
      ? DoctorPresentationMode.tui
      : DoctorPresentationMode.text;
}

bool resolveColor(
  TerminalCapabilities capabilities,
  ColorPreference preference,
) => switch (preference) {
  ColorPreference.always => true,
  ColorPreference.never => false,
  ColorPreference.auto => capabilities.supportsAnsi && !capabilities.noColor,
};
