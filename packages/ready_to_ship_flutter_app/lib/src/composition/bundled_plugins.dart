import 'package:path/path.dart' as p;

List<String> resolveBundledPluginCommand(
  List<String> command, {
  required String executable,
  required String script,
}) {
  if (command.length != 1 || !command.single.startsWith('@bundled:')) {
    return command;
  }
  final id = command.single.substring('@bundled:'.length);
  final isStandaloneExecutable =
      p.equals(executable, script) ||
      p.basename(executable) == p.basename(script);
  return isStandaloneExecutable
      ? [executable, '_plugin', id]
      : [executable, script, '_plugin', id];
}
