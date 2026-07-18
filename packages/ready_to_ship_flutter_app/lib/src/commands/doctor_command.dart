import 'dart:convert';
import 'dart:io';

import 'package:args/args.dart';
import 'package:ready_to_ship_core/ready_to_ship_core.dart';

import '../application/streaming_doctor_run.dart';
import '../config.dart';
import '../doctor_service.dart';
import '../plugin_client.dart';
import '../presentation/json_doctor_presenter.dart';
import '../presentation/plain_doctor_presenter.dart';
import '../presentation/presentation_mode.dart';
import '../presentation/presenter.dart';
import '../presentation/tui/dart_tui_app.dart';
import '../presentation/tui/doctor_tui_state.dart';
import '../process_plugin_client.dart';

typedef PluginCommandResolver = List<String> Function(List<String> command);
typedef PluginClientLoader =
    Future<PluginClient> Function(List<String> command);

final class DoctorCommand {
  DoctorCommand({
    required this.resolvePluginCommand,
    PluginClientLoader? pluginClientLoader,
    InteractiveDoctorRunner? interactiveDoctorRunner,
    Map<String, String>? environment,
  }) : pluginClientLoader = pluginClientLoader ?? _loadPluginClient,
       interactiveDoctorRunner =
           interactiveDoctorRunner ?? _runInteractiveDoctor,
       environment = environment ?? Platform.environment;

  final PluginCommandResolver resolvePluginCommand;
  final PluginClientLoader pluginClientLoader;
  final InteractiveDoctorRunner interactiveDoctorRunner;
  final Map<String, String> environment;

  Future<int> run({
    required String root,
    required ArgResults arguments,
    required StringSink out,
    required StringSink err,
    required TerminalCapabilities capabilities,
  }) async {
    final configFile = File('$root/.ready_to_ship.yaml');
    if (!configFile.existsSync()) {
      err.writeln(
        'Missing .ready_to_ship.yaml. Run ready-to-ship-flutter-app init.',
      );
      return 2;
    }
    final config = ProjectConfig.fromYaml(configFile.readAsStringSync());
    final apiKey = environment['OPENAI_API_KEY'];
    final executionConfig = apiKey != null && apiKey.trim().isNotEmpty
        ? config.withBundledPolicyIntelligence()
        : config;
    final lockFile = File('$root/ready_to_ship.lock');
    if (!lockFile.existsSync()) {
      err.writeln(
        'Missing ready_to_ship.lock. Run init or restore the committed lock file.',
      );
      return 2;
    }
    final lock = (jsonDecode(lockFile.readAsStringSync()) as Map)
        .cast<String, Object?>();
    if (lock['schemaVersion'] != '1.0.0' || lock['plugins'] is! List) {
      err.writeln('Invalid ready_to_ship.lock schema.');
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
        err.writeln(
          'Plugin ${plugin.id} is not present in ready_to_ship.lock.',
        );
        continue;
      }
      try {
        final client = await pluginClientLoader(
          resolvePluginCommand(plugin.command),
        );
        if (locked['version'] != client.manifest.version ||
            locked['protocol'] != client.manifest.protocolVersion) {
          err.writeln(
            'Plugin ${plugin.id} does not match ready_to_ship.lock '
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
    if (!identical(executionConfig, config)) {
      final bundledPolicy = executionConfig.plugins.singleWhere(
        (plugin) => plugin.id == 'policy_intelligence',
      );
      try {
        clients[bundledPolicy.id] = await pluginClientLoader(
          resolvePluginCommand(bundledPolicy.command),
        );
      } on Object catch (error) {
        err.writeln('Could not load plugin ${bundledPolicy.id}: $error');
      }
    }
    if (arguments['tui'] as bool && arguments['no-tui'] as bool) {
      throw const FormatException(
        '--tui and --no-tui cannot be used together.',
      );
    }
    final mode = selectPresentationMode(
      capabilities: capabilities,
      format: arguments['format']! as String,
      tuiPreference: arguments['tui'] as bool
          ? true
          : arguments['no-tui'] as bool
          ? false
          : null,
    );
    final color = ColorPreference.values.byName(arguments['color']! as String);
    final useColor = resolveColor(capabilities, color);
    final offline = arguments['offline'] as bool;
    final secretValues = environment.entries
        .where(
          (entry) => RegExp(
            'KEY|TOKEN|PASSWORD|SECRET',
            caseSensitive: false,
          ).hasMatch(entry.key),
        )
        .map((entry) => entry.value)
        .toList(growable: false);
    if (mode == DoctorPresentationMode.tui) {
      return interactiveDoctorRunner(
        StreamingDoctorRun(
          config: executionConfig,
          clients: clients,
          secretValues: secretValues,
        ),
        DoctorRunRequest(projectRoot: root, offline: offline),
        DoctorTuiState(
          session: DoctorSession(running: true),
          phase: DoctorTuiPhase.running,
        ),
        useColor,
      );
    }
    final report = await DoctorService().run(
      projectRoot: root,
      config: executionConfig,
      clients: clients,
      offline: offline,
      secretValues: secretValues,
    );
    if (mode == DoctorPresentationMode.json) {
      out.writeln(const JsonDoctorPresenter().present(report));
    } else {
      out.writeln(PlainDoctorPresenter(useColor: useColor).present(report));
    }
    if (report.diagnostics.isNotEmpty) return 2;
    return report.ready ? 0 : 1;
  }
}

Future<PluginClient> _loadPluginClient(List<String> command) =>
    ProcessPluginClient.load(command: command);

Future<int> _runInteractiveDoctor(
  DoctorRun run,
  DoctorRunRequest request,
  DoctorTuiState initialState,
  bool useColor,
) => DartTuiDoctorApp(
  request: request,
  useColor: useColor,
).run(run, initialState);
