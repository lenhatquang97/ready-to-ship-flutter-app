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

import 'commands/doctor_command.dart';
import 'composition/bundled_plugins.dart';
import 'config.dart';
import 'lifecycle.dart';
import 'policy_acceptance.dart';
import 'presentation/presentation_mode.dart';
import 'presentation/presenter.dart';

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
  TerminalCapabilities? terminalCapabilities,
  InteractiveDoctorRunner? interactiveDoctorRunner,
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
        ..addFlag('tui', negatable: false)
        ..addFlag('no-tui', negatable: false)
        ..addOption(
          'color',
          allowed: ['auto', 'always', 'never'],
          defaultsTo: 'auto',
        )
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
      'doctor' =>
        await DoctorCommand(
          resolvePluginCommand: _resolvePluginCommand,
          interactiveDoctorRunner: interactiveDoctorRunner,
        ).run(
          root: currentDirectory,
          arguments: parsed.command!,
          out: out,
          err: err,
          capabilities: terminalCapabilities ?? _detectTerminalCapabilities(),
        ),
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

TerminalCapabilities _detectTerminalCapabilities() => TerminalCapabilities(
  isInputTty: stdin.hasTerminal,
  isOutputTty: stdout.hasTerminal,
  term: Platform.environment['TERM'],
  noColor: Platform.environment.containsKey('NO_COLOR'),
  supportsAnsi: stdout.supportsAnsiEscapes,
);

List<String> _resolvePluginCommand(List<String> command) {
  return resolveBundledPluginCommand(
    command,
    executable: p.absolute(Platform.resolvedExecutable),
    script: p.absolute(Platform.script.toFilePath()),
  );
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
