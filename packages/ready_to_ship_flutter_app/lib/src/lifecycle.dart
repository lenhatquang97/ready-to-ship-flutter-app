import 'dart:convert';
import 'dart:io';

import 'config.dart';
import 'process_plugin_client.dart';

final class PluginManager {
  PluginManager({CommandExecutor? executor, String? dartExecutable})
    : executor = executor ?? executeCommand,
      dartExecutable = dartExecutable ?? Platform.resolvedExecutable;

  final CommandExecutor executor;
  final String dartExecutable;

  Future<void> add(String root, String package, {String? version}) async {
    final activate = [
      dartExecutable,
      'pub',
      'global',
      'activate',
      package,
      ?version,
    ];
    final activated = await executor(activate);
    if (activated.exitCode != 0) {
      throw PluginException('Could not activate $package: ${activated.stderr}');
    }
    final client = await ProcessPluginClient.load(
      command: [package],
      executor: executor,
    );
    final config = _readConfig(root);
    if (config.plugins.any((plugin) => plugin.id == client.manifest.id)) {
      throw FormatException(
        'Plugin ${client.manifest.id} is already configured.',
      );
    }
    final updated = _copyConfig(
      config,
      plugins: [
        ...config.plugins,
        PluginConfig(
          id: client.manifest.id,
          command: [package],
          package: package,
          version: client.manifest.version,
        ),
      ],
    );
    _writeConfig(root, updated);
    final lock = _readLock(root);
    final entries = (lock['plugins']! as List<Object?>)
        .cast<Map<Object?, Object?>>();
    lock['plugins'] = [
      ...entries,
      {
        'id': client.manifest.id,
        'package': package,
        'version': client.manifest.version,
        'protocol': client.manifest.protocolVersion,
      },
    ];
    _writeLock(root, lock);
  }

  Future<void> remove(String root, String id) async {
    final config = _readConfig(root);
    if (!config.plugins.any((plugin) => plugin.id == id)) {
      throw FormatException('Plugin $id is not configured.');
    }
    _writeConfig(
      root,
      _copyConfig(
        config,
        plugins: config.plugins.where((plugin) => plugin.id != id).toList(),
      ),
    );
    final lock = _readLock(root);
    lock['plugins'] = (lock['plugins']! as List<Object?>)
        .where((entry) => (entry! as Map)['id'] != id)
        .toList();
    _writeLock(root, lock);
  }

  Future<void> update(String root, [String? id]) async {
    final config = _readConfig(root);
    final targets = config.plugins.where(
      (plugin) => plugin.package != null && (id == null || plugin.id == id),
    );
    if (id != null && targets.isEmpty) {
      throw FormatException('External plugin $id is not configured.');
    }
    for (final plugin in targets.toList()) {
      await remove(root, plugin.id);
      await add(root, plugin.package!);
    }
  }

  List<PluginConfig> list(String root) => _readConfig(root).plugins;
}

Future<int> managePlugins(
  String root,
  List<String> arguments, {
  required StringSink out,
  required StringSink err,
}) async {
  final manager = PluginManager();
  try {
    switch (arguments.first) {
      case 'list':
        for (final plugin in manager.list(root)) {
          out.writeln('${plugin.id}\t${plugin.version ?? 'bundled'}');
        }
      case 'add':
        if (arguments.length < 2 || arguments.length > 3) {
          throw const FormatException(
            'plugin add requires <package> [version]',
          );
        }
        out.writeln(
          'Warning: plugins execute code with your user permissions. '
          'Only install packages you trust.',
        );
        await manager.add(
          root,
          arguments[1],
          version: arguments.length == 3 ? arguments[2] : null,
        );
        out.writeln('Plugin installed and locked.');
      case 'remove':
        if (arguments.length != 2) {
          throw const FormatException('plugin remove requires <plugin-id>');
        }
        await manager.remove(root, arguments[1]);
        out.writeln('Plugin ${arguments[1]} removed.');
      case 'update':
        if (arguments.length > 2) {
          throw const FormatException(
            'plugin update accepts at most [plugin-id]',
          );
        }
        await manager.update(root, arguments.length == 2 ? arguments[1] : null);
        out.writeln('Plugin lock updated.');
      default:
        throw FormatException('Unknown plugin action ${arguments.first}.');
    }
    return 0;
  } on Object catch (error) {
    err.writeln('Error: $error');
    return 2;
  }
}

ProjectConfig _readConfig(String root) {
  final file = File('$root/.ready_to_ship.yaml');
  if (!file.existsSync()) {
    throw const FormatException('Missing .ready_to_ship.yaml. Run init first.');
  }
  return ProjectConfig.fromYaml(file.readAsStringSync());
}

void _writeConfig(String root, ProjectConfig config) {
  File('$root/.ready_to_ship.yaml').writeAsStringSync(
    const JsonEncoder.withIndent('  ').convert(config.toJson()),
  );
}

Map<String, Object?> _readLock(String root) {
  final file = File('$root/ready_to_ship.lock');
  if (!file.existsSync()) {
    return {'schemaVersion': '1.0.0', 'plugins': <Object?>[]};
  }
  final lock = (jsonDecode(file.readAsStringSync()) as Map)
      .cast<String, Object?>();
  lock.putIfAbsent('plugins', () => <Object?>[]);
  return lock;
}

void _writeLock(String root, Map<String, Object?> lock) {
  File(
    '$root/ready_to_ship.lock',
  ).writeAsStringSync(const JsonEncoder.withIndent('  ').convert(lock));
}

ProjectConfig _copyConfig(
  ProjectConfig source, {
  required List<PluginConfig> plugins,
}) => ProjectConfig(
  threshold: source.threshold,
  platforms: source.platforms,
  networkAllowed: source.networkAllowed,
  weightOverrides: source.weightOverrides,
  plugins: plugins,
  attestations: source.attestations,
  acceptedPolicies: source.acceptedPolicies,
);
