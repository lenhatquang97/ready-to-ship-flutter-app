import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:ready_to_ship_plugin_sdk/ready_to_ship_plugin_sdk.dart';

import 'plugin_client.dart';

final class CommandOutput {
  const CommandOutput({
    required this.exitCode,
    required this.stdout,
    this.stderr = '',
  });

  final int exitCode;
  final String stdout;
  final String stderr;
}

typedef CommandExecutor =
    Future<CommandOutput> Function(
      List<String> command, {
      String? input,
      Duration timeout,
    });

final class PluginException implements Exception {
  const PluginException(this.message);
  final String message;

  @override
  String toString() => 'PluginException: $message';
}

final class ProcessPluginClient implements PluginClient {
  ProcessPluginClient._({
    required this.manifest,
    required this.command,
    required this.executor,
    required this.maxOutputBytes,
    required this.timeout,
  });

  static Future<ProcessPluginClient> load({
    required List<String> command,
    CommandExecutor executor = executeCommand,
    int maxOutputBytes = 1024 * 1024,
    Duration timeout = const Duration(minutes: 5),
  }) async {
    if (command.isEmpty) throw const PluginException('Command is empty.');
    final output = await executor([...command, '--manifest'], timeout: timeout);
    _validateOutput(output, maxOutputBytes);
    try {
      final manifest = PluginManifest.fromJson(
        (jsonDecode(output.stdout) as Map<String, Object?>),
      );
      return ProcessPluginClient._(
        manifest: manifest,
        command: command,
        executor: executor,
        maxOutputBytes: maxOutputBytes,
        timeout: timeout,
      );
    } on Object catch (error) {
      throw PluginException('Invalid manifest JSON: $error');
    }
  }

  @override
  final PluginManifest manifest;
  final List<String> command;
  final CommandExecutor executor;
  final int maxOutputBytes;
  final Duration timeout;

  @override
  Future<List<CheckResult>> check(CheckRequest request) async {
    final output = await executor(
      command,
      input: jsonEncode(request.toJson()),
      timeout: timeout,
    );
    _validateOutput(output, maxOutputBytes);
    try {
      final response = (jsonDecode(output.stdout) as Map)
          .cast<String, Object?>();
      if (response['protocolVersion'] != protocolVersion) {
        throw PluginException(
          'Unsupported response protocol ${response['protocolVersion']}.',
        );
      }
      return (response['results']! as List<Object?>)
          .map((item) => CheckResult.fromJson((item! as Map).cast()))
          .toList(growable: false);
    } on PluginException {
      rethrow;
    } on Object catch (error) {
      throw PluginException('Invalid check response JSON: $error');
    }
  }

  static void _validateOutput(CommandOutput output, int maxOutputBytes) {
    if (output.exitCode != 0) {
      throw PluginException(
        'Process exited ${output.exitCode}: ${output.stderr.trim()}',
      );
    }
    if (utf8.encode(output.stdout).length > maxOutputBytes) {
      throw PluginException('Output exceeded $maxOutputBytes bytes.');
    }
  }
}

Future<CommandOutput> executeCommand(
  List<String> command, {
  String? input,
  Duration timeout = const Duration(minutes: 5),
}) async {
  final process = await Process.start(command.first, command.skip(1).toList());
  if (input != null) process.stdin.writeln(input);
  await process.stdin.close();
  try {
    final values = await Future.wait<Object>([
      process.stdout.transform(utf8.decoder).join(),
      process.stderr.transform(utf8.decoder).join(),
      process.exitCode,
    ]).timeout(timeout);
    return CommandOutput(
      stdout: values[0] as String,
      stderr: values[1] as String,
      exitCode: values[2] as int,
    );
  } on TimeoutException {
    process.kill();
    throw PluginException('Process timed out after ${timeout.inSeconds}s.');
  }
}
