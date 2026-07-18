import 'dart:convert';
import 'dart:io';

import 'package:args/args.dart';
import 'package:path/path.dart' as p;
import 'package:ready_to_ship_android_release/ready_to_ship_android_release.dart';
import 'package:ready_to_ship_flutter_core/ready_to_ship_flutter_core.dart';
import 'package:ready_to_ship_ios_release/ready_to_ship_ios_release.dart';
import 'package:ready_to_ship_manual_release/ready_to_ship_manual_release.dart';
import 'package:ready_to_ship_playbook/ready_to_ship_playbook.dart';
import 'package:ready_to_ship_plugin_sdk/ready_to_ship_plugin_sdk.dart';
import 'package:ready_to_ship_policy_intelligence/ready_to_ship_policy_intelligence.dart';

import 'config.dart';
import 'doctor_service.dart';
import 'lifecycle.dart';
import 'plugin_client.dart';
import 'policy_acceptance.dart';
import 'process_plugin_client.dart';
import 'report_renderer.dart';

const _configName = '.ready_to_ship.yaml';
const _lockName = 'ready_to_ship.lock';
const _officialPluginIds = [
  'flutter_core',
  'android_release',
  'ios_release',
  'manual_release',
];

Future<int> runCli(
  List<String> arguments, {
  required String currentDirectory,
  required StringSink out,
  required StringSink err,
}) async {
  if (arguments.length >= 2 && arguments.first == '_plugin') {
    return _runBundledPlugin(
      arguments[1],
      arguments.skip(2).toList(),
      out,
      err,
    );
  }
  final parser = ArgParser()
    ..addCommand('init')
    ..addCommand(
      'doctor',
      ArgParser()
        ..addOption('format', allowed: ['text', 'json'], defaultsTo: 'text')
        ..addFlag('offline', negatable: false),
    )
    ..addCommand('plugin')
    ..addCommand('policy')
    ..addFlag('help', abbr: 'h', negatable: false);

  try {
    final parsed = parser.parse(arguments);
    if (parsed['help'] as bool || parsed.command == null) {
      out.writeln(_usage(parser));
      return parsed.command == null && !(parsed['help'] as bool) ? 2 : 0;
    }
    return switch (parsed.command!.name) {
      'init' => _initProject(currentDirectory, out),
      'doctor' => await _doctor(currentDirectory, parsed.command!, out, err),
      'plugin' => await _pluginCommand(
        currentDirectory,
        parsed.command!.arguments,
        out,
        err,
      ),
      'policy' => _policyCommand(
        currentDirectory,
        parsed.command!.arguments,
        out,
        err,
      ),
      _ => 2,
    };
  } on Object catch (error) {
    err.writeln('Error: $error');
    return 2;
  }
}

int _initProject(String root, StringSink out) {
  final configFile = File('$root/$_configName');
  if (configFile.existsSync()) {
    throw const FormatException('Project is already initialized.');
  }
  final plugins = _officialPluginIds
      .map((id) => PluginConfig(id: id, command: ['@bundled:$id']))
      .toList();
  final config = ProjectConfig(plugins: plugins);
  configFile.writeAsStringSync(
    const JsonEncoder.withIndent('  ').convert(config.toJson()),
  );
  File('$root/$_lockName').writeAsStringSync(
    const JsonEncoder.withIndent('  ').convert({
      'schemaVersion': '1.0.0',
      'plugins': [
        for (final id in _officialPluginIds)
          {
            'id': id,
            'source': 'bundled',
            'version': '0.1.0',
            'protocol': '1.0.0',
          },
      ],
    }),
  );
  out.writeln('Created $_configName and $_lockName.');
  return 0;
}

Future<int> _doctor(
  String root,
  ArgResults arguments,
  StringSink out,
  StringSink err,
) async {
  final configFile = File('$root/$_configName');
  if (!configFile.existsSync()) {
    err.writeln('Missing $_configName. Run ready-to-ship-flutter-app init.');
    return 2;
  }
  final config = ProjectConfig.fromYaml(configFile.readAsStringSync());
  final lockFile = File('$root/$_lockName');
  if (!lockFile.existsSync()) {
    err.writeln(
      'Missing $_lockName. Run init or restore the committed lock file.',
    );
    return 2;
  }
  final lock = (jsonDecode(lockFile.readAsStringSync()) as Map)
      .cast<String, Object?>();
  if (lock['schemaVersion'] != '1.0.0' || lock['plugins'] is! List) {
    err.writeln('Invalid $_lockName schema.');
    return 2;
  }
  final lockedPlugins = {
    for (final entry
        in (lock['plugins']! as List<Object?>).cast<Map<Object?, Object?>>())
      entry['id']! as String: entry.cast<String, Object?>(),
  };
  final clients = <String, PluginClient>{};
  for (final plugin in config.plugins) {
    final locked = lockedPlugins[plugin.id];
    if (locked == null) {
      err.writeln('Plugin ${plugin.id} is not present in $_lockName.');
      continue;
    }
    try {
      final client = await ProcessPluginClient.load(
        command: _resolvePluginCommand(plugin.command),
      );
      if (locked['version'] != client.manifest.version ||
          locked['protocol'] != client.manifest.protocolVersion) {
        err.writeln(
          'Plugin ${plugin.id} does not match $_lockName '
          '(locked ${locked['version']}/${locked['protocol']}, '
          'found ${client.manifest.version}/${client.manifest.protocolVersion}).',
        );
        continue;
      }
      clients[plugin.id] = client;
    } on Object catch (error) {
      err.writeln('Could not load plugin ${plugin.id}: $error');
    }
  }
  final report = await DoctorService().run(
    projectRoot: root,
    config: config,
    clients: clients,
    offline: arguments['offline'] as bool,
    secretValues: Platform.environment.entries
        .where(
          (entry) => RegExp(
            'KEY|TOKEN|PASSWORD|SECRET',
            caseSensitive: false,
          ).hasMatch(entry.key),
        )
        .map((entry) => entry.value),
  );
  if (arguments['format'] == 'json') {
    out.writeln(renderJsonReport(report));
  } else {
    out.writeln(renderTextReport(report, useColor: stdout.supportsAnsiEscapes));
  }
  if (report.diagnostics.isNotEmpty) return 2;
  return report.ready ? 0 : 1;
}

List<String> _resolvePluginCommand(List<String> command) {
  if (command.length == 1 && command.single.startsWith('@bundled:')) {
    final id = command.single.substring('@bundled:'.length);
    final executable = p.absolute(Platform.resolvedExecutable);
    final script = p.absolute(Platform.script.toFilePath());
    return p.equals(executable, script)
        ? [executable, '_plugin', id]
        : [executable, script, '_plugin', id];
  }
  return command;
}

Future<int> _runBundledPlugin(
  String id,
  List<String> arguments,
  StringSink out,
  StringSink err,
) async {
  final plugin = switch (id) {
    'flutter_core' => FlutterCorePlugin(),
    'android_release' => AndroidReleasePlugin(),
    'ios_release' => IosReleasePlugin(),
    'manual_release' => ManualReleasePlugin(),
    'policy_intelligence' => PolicyIntelligencePlugin(),
    'playbook' => PlaybookPlugin(),
    _ => null,
  };
  if (plugin == null) {
    err.writeln('Unknown bundled plugin $id.');
    return 2;
  }
  try {
    await runPlugin(plugin, arguments: arguments, output: out);
    return 0;
  } on Object catch (error) {
    err.writeln('Plugin $id failed: $error');
    return 2;
  }
}

Future<int> _pluginCommand(
  String root,
  List<String> arguments,
  StringSink out,
  StringSink err,
) async {
  if (arguments.isEmpty) {
    err.writeln(
      'Usage: ready-to-ship-flutter-app plugin <add|remove|list|update>',
    );
    return 2;
  }
  return managePlugins(root, arguments, out: out, err: err);
}

int _policyCommand(
  String root,
  List<String> arguments,
  StringSink out,
  StringSink err,
) {
  if (arguments.length != 2 || arguments.first != 'accept') {
    err.writeln('Usage: ready-to-ship-flutter-app policy accept <proposal-id>');
    return 2;
  }
  return acceptPolicyProposal(root, arguments[1], out: out, err: err);
}

String _usage(ArgParser parser) =>
    '''
Ready-to-Ship Flutter App

Usage: ready-to-ship-flutter-app <command>

Commands:
  init                     Create project policy and lock files
  doctor [--format json]   Evaluate production readiness
  plugin <action>          Manage plugin packages
  policy accept <id>       Accept an advisory policy proposal

${parser.usage}
''';
