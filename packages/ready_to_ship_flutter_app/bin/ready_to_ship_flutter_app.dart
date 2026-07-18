import 'dart:io';

import 'package:ready_to_ship_flutter_app/ready_to_ship_flutter_app.dart';

Future<void> main(List<String> arguments) async {
  exitCode = await runCli(
    arguments,
    currentDirectory: Directory.current.path,
    out: stdout,
    err: stderr,
  );
}
