typedef TerminalLifecycle = Future<void> Function();

/// Guards resources owned around an interactive terminal session.
///
/// The physical raw mode, alternate screen, cursor, and signal lifecycle are
/// owned by `dart_tui`. These hooks make surrounding resources independently
/// testable and guarantee cleanup when the framework or application throws.
final class TerminalRuntime {
  TerminalRuntime({TerminalLifecycle? enter, TerminalLifecycle? restore})
    : _enter = enter ?? _noop,
      _restore = restore ?? _noop;

  final TerminalLifecycle _enter;
  final TerminalLifecycle _restore;

  Future<T> runGuarded<T>(Future<T> Function() action) async {
    await _enter();
    try {
      return await action();
    } finally {
      await _restore();
    }
  }

  static Future<void> _noop() async {}
}
