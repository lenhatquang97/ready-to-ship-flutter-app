import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'models.dart';
import 'plugin.dart';

Future<void> runPlugin(
  ReadyToShipPlugin plugin, {
  List<String>? arguments,
  Stream<String>? input,
  StringSink? output,
}) async {
  final args = arguments ?? Platform.executableArguments;
  final sink = output ?? stdout;
  if (args.contains('--manifest')) {
    sink.writeln(jsonEncode(plugin.manifest.toJson()));
    return;
  }
  final lines =
      input ?? stdin.transform(utf8.decoder).transform(const LineSplitter());
  final line = await lines.first;
  final request = CheckRequest.fromJson(
    (jsonDecode(line) as Map<String, Object?>),
  );
  if (request.protocolVersion != protocolVersion) {
    throw StateError('Unsupported protocol ${request.protocolVersion}');
  }
  final results = await plugin.check(request);
  sink.writeln(
    jsonEncode({
      'protocolVersion': protocolVersion,
      'results': results.map((result) => result.toJson()).toList(),
    }),
  );
}
