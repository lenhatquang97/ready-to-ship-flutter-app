const protocolVersion = '1.0.0';
const reportSchemaVersion = '1.0.0';

enum CheckStatus { pass, warning, fail, skipped, manual }

CheckStatus _statusFromJson(Object? value) {
  return CheckStatus.values.firstWhere(
    (status) => status.name == value,
    orElse: () => throw FormatException('Unknown check status: $value'),
  );
}

final class CheckDefinition {
  const CheckDefinition({
    required this.id,
    required this.title,
    required this.category,
    required this.defaultWeight,
    this.critical = false,
  });

  factory CheckDefinition.fromJson(Map<String, Object?> json) =>
      CheckDefinition(
        id: json['id']! as String,
        title: json['title']! as String,
        category: json['category']! as String,
        defaultWeight: (json['defaultWeight']! as num).toDouble(),
        critical: json['critical'] as bool? ?? false,
      );

  final String id;
  final String title;
  final String category;
  final double defaultWeight;
  final bool critical;

  Map<String, Object?> toJson() => {
    'id': id,
    'title': title,
    'category': category,
    'defaultWeight': defaultWeight,
    'critical': critical,
  };

  @override
  bool operator ==(Object other) =>
      other is CheckDefinition &&
      id == other.id &&
      title == other.title &&
      category == other.category &&
      defaultWeight == other.defaultWeight &&
      critical == other.critical;

  @override
  int get hashCode => Object.hash(id, title, category, defaultWeight, critical);
}

final class PluginManifest {
  const PluginManifest({
    required this.id,
    required this.name,
    required this.version,
    required this.protocolVersion,
    required this.supportedPlatforms,
    required this.requiresNetwork,
    required this.checks,
  });

  factory PluginManifest.fromJson(Map<String, Object?> json) => PluginManifest(
    id: json['id']! as String,
    name: json['name']! as String,
    version: json['version']! as String,
    protocolVersion: json['protocolVersion']! as String,
    supportedPlatforms: (json['supportedPlatforms']! as List<Object?>)
        .cast<String>()
        .toSet(),
    requiresNetwork: json['requiresNetwork']! as bool,
    checks: (json['checks']! as List<Object?>)
        .map((item) => CheckDefinition.fromJson((item! as Map).cast()))
        .toList(growable: false),
  );

  final String id;
  final String name;
  final String version;
  final String protocolVersion;
  final Set<String> supportedPlatforms;
  final bool requiresNetwork;
  final List<CheckDefinition> checks;

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'version': version,
    'protocolVersion': protocolVersion,
    'supportedPlatforms': supportedPlatforms.toList()..sort(),
    'requiresNetwork': requiresNetwork,
    'checks': checks.map((check) => check.toJson()).toList(),
  };

  @override
  bool operator ==(Object other) =>
      other is PluginManifest &&
      id == other.id &&
      name == other.name &&
      version == other.version &&
      protocolVersion == other.protocolVersion &&
      _setEquals(supportedPlatforms, other.supportedPlatforms) &&
      requiresNetwork == other.requiresNetwork &&
      _listEquals(checks, other.checks);

  @override
  int get hashCode => Object.hash(
    id,
    name,
    version,
    protocolVersion,
    Object.hashAll(supportedPlatforms),
    requiresNetwork,
    Object.hashAll(checks),
  );
}

final class CheckRequest {
  const CheckRequest({
    required this.protocolVersion,
    required this.projectRoot,
    required this.platforms,
    required this.offline,
    this.configuration = const {},
    this.environment = const {},
  });

  factory CheckRequest.fromJson(Map<String, Object?> json) => CheckRequest(
    protocolVersion: json['protocolVersion']! as String,
    projectRoot: json['projectRoot']! as String,
    platforms: (json['platforms']! as List<Object?>).cast<String>().toSet(),
    offline: json['offline']! as bool,
    configuration: ((json['configuration'] as Map?) ?? const {}).cast(),
    environment: ((json['environment'] as Map?) ?? const {}).cast(),
  );

  final String protocolVersion;
  final String projectRoot;
  final Set<String> platforms;
  final bool offline;
  final Map<String, Object?> configuration;
  final Map<String, String> environment;

  Map<String, Object?> toJson() => {
    'protocolVersion': protocolVersion,
    'projectRoot': projectRoot,
    'platforms': platforms.toList()..sort(),
    'offline': offline,
    'configuration': configuration,
    'environment': environment,
  };

  @override
  bool operator ==(Object other) =>
      other is CheckRequest &&
      protocolVersion == other.protocolVersion &&
      projectRoot == other.projectRoot &&
      _setEquals(platforms, other.platforms) &&
      offline == other.offline &&
      _mapEquals(configuration, other.configuration) &&
      _mapEquals(environment, other.environment);

  @override
  int get hashCode => Object.hash(
    protocolVersion,
    projectRoot,
    Object.hashAll(platforms),
    offline,
    Object.hashAll(configuration.entries),
    Object.hashAll(environment.entries),
  );
}

final class CheckResult {
  const CheckResult({
    required this.checkId,
    required this.status,
    required this.summary,
    this.evidence = const [],
    this.remediation,
    this.durationMilliseconds = 0,
    this.metadata = const {},
  });

  factory CheckResult.fromJson(Map<String, Object?> json) => CheckResult(
    checkId: json['checkId']! as String,
    status: _statusFromJson(json['status']),
    summary: json['summary']! as String,
    evidence: ((json['evidence'] as List?) ?? const []).cast<String>(),
    remediation: json['remediation'] as String?,
    durationMilliseconds: json['durationMilliseconds'] as int? ?? 0,
    metadata: ((json['metadata'] as Map?) ?? const {}).cast(),
  );

  final String checkId;
  final CheckStatus status;
  final String summary;
  final List<String> evidence;
  final String? remediation;
  final int durationMilliseconds;
  final Map<String, Object?> metadata;

  Map<String, Object?> toJson() => {
    'checkId': checkId,
    'status': status.name,
    'summary': summary,
    'evidence': evidence,
    if (remediation != null) 'remediation': remediation,
    'durationMilliseconds': durationMilliseconds,
    'metadata': metadata,
  };

  @override
  bool operator ==(Object other) =>
      other is CheckResult &&
      checkId == other.checkId &&
      status == other.status &&
      summary == other.summary &&
      _listEquals(evidence, other.evidence) &&
      remediation == other.remediation &&
      durationMilliseconds == other.durationMilliseconds &&
      _mapEquals(metadata, other.metadata);

  @override
  int get hashCode => Object.hash(
    checkId,
    status,
    summary,
    Object.hashAll(evidence),
    remediation,
    durationMilliseconds,
    Object.hashAll(metadata.entries),
  );
}

final class DoctorReport {
  const DoctorReport({
    required this.score,
    required this.threshold,
    required this.ready,
    required this.hasCriticalFailure,
    required this.categoryScores,
    required this.results,
    this.schemaVersion = reportSchemaVersion,
    this.diagnostics = const [],
  });

  final String schemaVersion;
  final double score;
  final double threshold;
  final bool ready;
  final bool hasCriticalFailure;
  final Map<String, double> categoryScores;
  final List<CheckResult> results;
  final List<String> diagnostics;

  Map<String, Object?> toJson() => {
    'schemaVersion': schemaVersion,
    'score': score,
    'threshold': threshold,
    'ready': ready,
    'hasCriticalFailure': hasCriticalFailure,
    'categoryScores': categoryScores,
    'results': results.map((result) => result.toJson()).toList(),
    'diagnostics': diagnostics,
  };
}

bool _listEquals(List<Object?> left, List<Object?> right) {
  if (left.length != right.length) return false;
  for (var index = 0; index < left.length; index++) {
    if (left[index] != right[index]) return false;
  }
  return true;
}

bool _setEquals(Set<Object?> left, Set<Object?> right) =>
    left.length == right.length && left.containsAll(right);

bool _mapEquals(Map<Object?, Object?> left, Map<Object?, Object?> right) {
  if (left.length != right.length) return false;
  return left.entries.every((entry) => right[entry.key] == entry.value);
}
