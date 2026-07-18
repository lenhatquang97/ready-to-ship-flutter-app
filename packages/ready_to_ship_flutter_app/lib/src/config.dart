import 'package:yaml/yaml.dart';

final class PluginConfig {
  const PluginConfig({
    required this.id,
    required this.command,
    this.package,
    this.version,
    this.configuration = const {},
  });

  factory PluginConfig.fromMap(Map<String, Object?> map) => PluginConfig(
    id: map['id']! as String,
    command: (map['command']! as List<Object?>).cast<String>(),
    package: map['package'] as String?,
    version: map['version'] as String?,
    configuration: ((map['configuration'] as Map?) ?? const {}).cast(),
  );

  final String id;
  final List<String> command;
  final String? package;
  final String? version;
  final Map<String, Object?> configuration;

  Map<String, Object?> toJson() => {
    'id': id,
    'command': command,
    if (package != null) 'package': package,
    if (version != null) 'version': version,
    if (configuration.isNotEmpty) 'configuration': configuration,
  };
}

final class ProjectConfig {
  ProjectConfig({
    this.threshold = 90,
    this.platforms = const {'android'},
    this.networkAllowed = false,
    this.weightOverrides = const {},
    this.plugins = const [],
    this.attestations = const {},
    this.acceptedPolicies = const [],
  }) {
    if (threshold < 0 || threshold > 100) {
      throw const FormatException('threshold must be between 0 and 100');
    }
    if (!platforms.every(const {'android'}.contains)) {
      throw const FormatException('platforms may contain only android');
    }
  }

  factory ProjectConfig.fromYaml(String source) {
    final yaml = loadYaml(source);
    if (yaml is! YamlMap) {
      throw const FormatException('Configuration must be a YAML map');
    }
    final map = _plain(yaml) as Map<String, Object?>;
    return ProjectConfig.fromMap(map);
  }

  factory ProjectConfig.fromMap(Map<String, Object?> map) => ProjectConfig(
    threshold: (map['threshold'] as num?)?.toDouble() ?? 90,
    platforms: ((map['platforms'] as List?) ?? const ['android'])
        .cast<String>()
        .toSet(),
    networkAllowed: map['networkAllowed'] as bool? ?? false,
    weightOverrides: ((map['weights'] as Map?) ?? const {}).map(
      (key, value) => MapEntry(key as String, (value as num).toDouble()),
    ),
    plugins: ((map['plugins'] as List?) ?? const [])
        .map((value) => PluginConfig.fromMap((value as Map).cast()))
        .toList(growable: false),
    attestations: ((map['attestations'] as Map?) ?? const {}).map(
      (key, value) =>
          MapEntry(key as String, (value as Map).cast<String, Object?>()),
    ),
    acceptedPolicies: ((map['acceptedPolicies'] as List?) ?? const [])
        .cast<Map<Object?, Object?>>()
        .map((value) => value.cast<String, Object?>())
        .toList(growable: false),
  );

  final double threshold;
  final Set<String> platforms;
  final bool networkAllowed;
  final Map<String, double> weightOverrides;
  final List<PluginConfig> plugins;
  final Map<String, Map<String, Object?>> attestations;
  final List<Map<String, Object?>> acceptedPolicies;

  ProjectConfig copyWith({List<PluginConfig>? plugins}) => ProjectConfig(
    threshold: threshold,
    platforms: platforms,
    networkAllowed: networkAllowed,
    weightOverrides: weightOverrides,
    plugins: plugins ?? this.plugins,
    attestations: attestations,
    acceptedPolicies: acceptedPolicies,
  );

  ProjectConfig withBundledPolicyIntelligence() {
    if (plugins.any((plugin) => plugin.id == 'policy_intelligence')) {
      return this;
    }
    return copyWith(
      plugins: List<PluginConfig>.unmodifiable([
        ...plugins,
        const PluginConfig(
          id: 'policy_intelligence',
          command: ['@bundled:policy_intelligence'],
        ),
      ]),
    );
  }

  Map<String, Object?> toJson() => {
    'threshold': threshold,
    'platforms': platforms.toList()..sort(),
    'networkAllowed': networkAllowed,
    'weights': weightOverrides,
    'plugins': plugins.map((plugin) => plugin.toJson()).toList(),
    'attestations': attestations,
    'acceptedPolicies': acceptedPolicies,
  };
}

Object? _plain(Object? value) {
  if (value is YamlMap) {
    return value.map<String, Object?>(
      (key, item) => MapEntry(key.toString(), _plain(item)),
    );
  }
  if (value is YamlList) return value.map(_plain).toList();
  return value;
}
