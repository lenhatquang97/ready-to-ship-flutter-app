import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:ready_to_ship_plugin_sdk/ready_to_ship_plugin_sdk.dart';

enum PolicyFindingStatus { pass, warning, fail, notApplicable }

enum PolicyFindingSeverity { warning, error }

const policySnapshotEvidenceFields = <String>{
  'appVersion',
  'applicationId',
  'releaseSigningPresent',
  'targetApi',
  'acceptedMinimum',
  'cleartextTrafficEnabled',
  'declaredDangerousPermissions',
  'undisclosedPermissions',
  'exportedComponentCount',
};

const policySnapshotCheckIds = <String>{
  'flutter.project',
  'flutter.version',
  'flutter.dependencies',
  'flutter.analyze',
  'flutter.tests',
  'flutter.android_build',
  'flutter.secrets',
  'android.application_id',
  'android.signing',
  'android.target_api',
  'android.network_security',
  'android.permission_disclosures',
  'android.exported_components',
};

final class PolicyArtifact {
  factory PolicyArtifact({
    required Uri sourceUrl,
    required DateTime retrievedAt,
    required String contentHash,
    required String content,
    String? etag,
    String? lastModified,
  }) {
    _validateOfficialAndroidSource(sourceUrl);
    if (content.isEmpty || content.length > _maxPolicyContentLength) {
      throw const FormatException('Policy content has an invalid length.');
    }
    _validateHash(contentHash, field: 'contentHash');
    final calculatedHash = sha256.convert(utf8.encode(content)).toString();
    if (contentHash != calculatedHash) {
      throw const FormatException(
        'Policy contentHash does not match the policy content.',
      );
    }
    _validateOptionalString(etag, field: 'etag', maximum: 1024);
    _validateOptionalString(lastModified, field: 'lastModified', maximum: 1024);
    return PolicyArtifact._(
      sourceUrl: sourceUrl,
      retrievedAt: retrievedAt.toUtc(),
      contentHash: contentHash,
      content: content,
      etag: etag,
      lastModified: lastModified,
    );
  }

  const PolicyArtifact._({
    required this.sourceUrl,
    required this.retrievedAt,
    required this.contentHash,
    required this.content,
    required this.etag,
    required this.lastModified,
  });

  final Uri sourceUrl;
  final DateTime retrievedAt;
  final String contentHash;
  final String content;
  final String? etag;
  final String? lastModified;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PolicyArtifact &&
          sourceUrl == other.sourceUrl &&
          retrievedAt == other.retrievedAt &&
          contentHash == other.contentHash &&
          content == other.content &&
          etag == other.etag &&
          lastModified == other.lastModified;

  @override
  int get hashCode => Object.hash(
    sourceUrl,
    retrievedAt,
    contentHash,
    content,
    etag,
    lastModified,
  );
}

final class PolicyFinding {
  factory PolicyFinding({
    required String ruleId,
    required String title,
    required PolicyFindingStatus status,
    required PolicyFindingSeverity severity,
    required String reason,
    required Iterable<String> evidenceFields,
    required String remediation,
    required Uri sourceUrl,
    required String contentHash,
    required String policyReference,
  }) {
    _validateString(
      ruleId,
      field: 'ruleId',
      maximum: 128,
      pattern: _ruleIdPattern,
    );
    _validateString(title, field: 'title', maximum: 200);
    _validateString(reason, field: 'reason', maximum: 2000);
    _validateString(remediation, field: 'remediation', maximum: 2000);
    _validateString(policyReference, field: 'policyReference', maximum: 500);
    _validateOfficialAndroidSource(sourceUrl);
    _validateHash(contentHash, field: 'contentHash');
    final frozenEvidence = List<String>.unmodifiable(evidenceFields);
    _validateEvidenceFields(frozenEvidence);
    return PolicyFinding._(
      ruleId: ruleId,
      title: title,
      status: status,
      severity: severity,
      reason: reason,
      evidenceFields: frozenEvidence,
      remediation: remediation,
      sourceUrl: sourceUrl,
      contentHash: contentHash,
      policyReference: policyReference,
    );
  }

  const PolicyFinding._({
    required this.ruleId,
    required this.title,
    required this.status,
    required this.severity,
    required this.reason,
    required this.evidenceFields,
    required this.remediation,
    required this.sourceUrl,
    required this.contentHash,
    required this.policyReference,
  });

  final String ruleId;
  final String title;
  final PolicyFindingStatus status;
  final PolicyFindingSeverity severity;
  final String reason;
  final List<String> evidenceFields;
  final String remediation;
  final Uri sourceUrl;
  final String contentHash;
  final String policyReference;

  Map<String, Object?> toJson() => <String, Object?>{
    'ruleId': ruleId,
    'title': title,
    'status': _statusToJson(status),
    'severity': severity.name,
    'reason': reason,
    'evidenceFields': evidenceFields.toList(),
    'remediation': remediation,
    'sourceUrl': sourceUrl.toString(),
    'contentHash': contentHash,
    'policyReference': policyReference,
  };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PolicyFinding &&
          ruleId == other.ruleId &&
          title == other.title &&
          status == other.status &&
          severity == other.severity &&
          reason == other.reason &&
          _listEquals(evidenceFields, other.evidenceFields) &&
          remediation == other.remediation &&
          sourceUrl == other.sourceUrl &&
          contentHash == other.contentHash &&
          policyReference == other.policyReference;

  @override
  int get hashCode => Object.hash(
    ruleId,
    title,
    status,
    severity,
    reason,
    Object.hashAll(evidenceFields),
    remediation,
    sourceUrl,
    contentHash,
    policyReference,
  );
}

final class PolicyAnalysis {
  factory PolicyAnalysis({required Iterable<PolicyFinding> findings}) {
    final frozenFindings = List<PolicyFinding>.unmodifiable(findings);
    _validateUniqueRuleIds(frozenFindings);
    if (frozenFindings.length > _maxFindings) {
      throw const FormatException(
        'Policy analysis contains too many findings.',
      );
    }
    return PolicyAnalysis._(frozenFindings);
  }

  const PolicyAnalysis._(this.findings);

  factory PolicyAnalysis.parseStrict(
    Object? value, {
    required PolicyArtifact artifact,
    Map<String, Object?>? snapshot,
  }) {
    final json = _strictMap(value, const {'findings'}, 'policy analysis');
    final findingsValue = json['findings'];
    if (findingsValue is! List || findingsValue.length > _maxFindings) {
      throw const FormatException('findings must be a bounded array.');
    }
    final availableEvidence = snapshot == null
        ? null
        : _availableEvidenceReferences(snapshot);
    final findings = <PolicyFinding>[];
    for (final value in findingsValue) {
      final findingJson = _strictMap(
        value,
        _policyFindingFields,
        'policy finding',
      );
      final evidenceFields = _stringList(
        findingJson['evidenceFields'],
        field: 'evidenceFields',
        maximum: _maxEvidenceFields,
      );
      _validateEvidenceFields(
        evidenceFields,
        availableEvidence: availableEvidence,
      );
      final sourceUrlString = _requiredString(
        findingJson,
        'sourceUrl',
        maximum: 2048,
      );
      final sourceUrl = Uri.tryParse(sourceUrlString);
      if (sourceUrl == null ||
          sourceUrlString != artifact.sourceUrl.toString()) {
        throw const FormatException(
          'Finding sourceUrl does not match the policy artifact.',
        );
      }
      final contentHash = _requiredString(
        findingJson,
        'contentHash',
        maximum: 64,
      );
      if (contentHash != artifact.contentHash) {
        throw const FormatException(
          'Finding contentHash does not match the policy artifact.',
        );
      }
      findings.add(
        PolicyFinding(
          ruleId: _requiredString(
            findingJson,
            'ruleId',
            maximum: 128,
            pattern: _ruleIdPattern,
          ),
          title: _requiredString(findingJson, 'title', maximum: 200),
          status: _parseStatus(findingJson['status']),
          severity: _parseSeverity(findingJson['severity']),
          reason: _requiredString(findingJson, 'reason', maximum: 2000),
          evidenceFields: evidenceFields,
          remediation: _requiredString(
            findingJson,
            'remediation',
            maximum: 2000,
          ),
          sourceUrl: sourceUrl,
          contentHash: contentHash,
          policyReference: _requiredString(
            findingJson,
            'policyReference',
            maximum: 500,
          ),
        ),
      );
    }
    return PolicyAnalysis(findings: findings);
  }

  final List<PolicyFinding> findings;

  Map<String, Object?> toJson() => <String, Object?>{
    'findings': findings.map((finding) => finding.toJson()).toList(),
  };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PolicyAnalysis && _listEquals(findings, other.findings);

  @override
  int get hashCode => Object.hashAll(findings);
}

final class PolicyCacheKey {
  factory PolicyCacheKey({
    required String schemaVersion,
    required String sourceUrl,
    required String contentHash,
    required String snapshotHash,
    required String model,
    required String promptVersion,
  }) {
    _validateString(schemaVersion, field: 'schemaVersion', maximum: 64);
    _validateString(sourceUrl, field: 'sourceUrl', maximum: 2048);
    final parsedSourceUrl = Uri.tryParse(sourceUrl);
    if (parsedSourceUrl == null || parsedSourceUrl.toString() != sourceUrl) {
      throw const FormatException('sourceUrl must be a canonical URI.');
    }
    _validateOfficialAndroidSource(parsedSourceUrl);
    _validateString(contentHash, field: 'contentHash', maximum: 256);
    _validateString(snapshotHash, field: 'snapshotHash', maximum: 256);
    _validateString(model, field: 'model', maximum: 256);
    _validateString(promptVersion, field: 'promptVersion', maximum: 64);
    return PolicyCacheKey._(
      schemaVersion: schemaVersion,
      sourceUrl: sourceUrl,
      contentHash: contentHash,
      snapshotHash: snapshotHash,
      model: model,
      promptVersion: promptVersion,
    );
  }

  const PolicyCacheKey._({
    required this.schemaVersion,
    required this.sourceUrl,
    required this.contentHash,
    required this.snapshotHash,
    required this.model,
    required this.promptVersion,
  });

  factory PolicyCacheKey.parseStrict(Object? value) {
    final json = _strictMap(value, _policyCacheKeyFields, 'policy cache key');
    return PolicyCacheKey(
      schemaVersion: _requiredString(json, 'schemaVersion', maximum: 64),
      sourceUrl: _requiredString(json, 'sourceUrl', maximum: 2048),
      contentHash: _requiredString(json, 'contentHash', maximum: 256),
      snapshotHash: _requiredString(json, 'snapshotHash', maximum: 256),
      model: _requiredString(json, 'model', maximum: 256),
      promptVersion: _requiredString(json, 'promptVersion', maximum: 64),
    );
  }

  final String schemaVersion;
  final String sourceUrl;
  final String contentHash;
  final String snapshotHash;
  final String model;
  final String promptVersion;

  PolicyCacheKey copyWith({
    String? schemaVersion,
    String? sourceUrl,
    String? contentHash,
    String? snapshotHash,
    String? model,
    String? promptVersion,
  }) => PolicyCacheKey(
    schemaVersion: schemaVersion ?? this.schemaVersion,
    sourceUrl: sourceUrl ?? this.sourceUrl,
    contentHash: contentHash ?? this.contentHash,
    snapshotHash: snapshotHash ?? this.snapshotHash,
    model: model ?? this.model,
    promptVersion: promptVersion ?? this.promptVersion,
  );

  Map<String, Object?> toJson() => <String, Object?>{
    'schemaVersion': schemaVersion,
    'sourceUrl': sourceUrl,
    'contentHash': contentHash,
    'snapshotHash': snapshotHash,
    'model': model,
    'promptVersion': promptVersion,
  };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PolicyCacheKey &&
          schemaVersion == other.schemaVersion &&
          sourceUrl == other.sourceUrl &&
          contentHash == other.contentHash &&
          snapshotHash == other.snapshotHash &&
          model == other.model &&
          promptVersion == other.promptVersion;

  @override
  int get hashCode => Object.hash(
    schemaVersion,
    sourceUrl,
    contentHash,
    snapshotHash,
    model,
    promptVersion,
  );
}

CheckStatus aggregatePolicyStatus(List<PolicyFinding> findings) {
  final applicable = findings
      .where((finding) => finding.status != PolicyFindingStatus.notApplicable)
      .toList();
  if (applicable.isEmpty) return CheckStatus.skipped;
  if (applicable.any((finding) => finding.status == PolicyFindingStatus.fail)) {
    return CheckStatus.fail;
  }
  if (applicable.any(
    (finding) => finding.status == PolicyFindingStatus.warning,
  )) {
    return CheckStatus.warning;
  }
  return CheckStatus.pass;
}

const _maxPolicyContentLength = 50000;
const _maxFindings = 100;
const _maxEvidenceFields = 32;
const _policyFindingFields = <String>{
  'ruleId',
  'title',
  'status',
  'severity',
  'reason',
  'evidenceFields',
  'remediation',
  'sourceUrl',
  'contentHash',
  'policyReference',
};
const _policyCacheKeyFields = <String>{
  'schemaVersion',
  'sourceUrl',
  'contentHash',
  'snapshotHash',
  'model',
  'promptVersion',
};
final _ruleIdPattern = RegExp(r'^[A-Za-z0-9][A-Za-z0-9._-]*$');
final _hashPattern = RegExp(r'^[a-f0-9]{64}$');

void _validateOfficialAndroidSource(Uri sourceUrl) {
  final isGooglePlaySupport =
      sourceUrl.host == 'support.google.com' &&
      (sourceUrl.path == '/googleplay/android-developer' ||
          sourceUrl.path.startsWith('/googleplay/android-developer/'));
  final isAndroidDeveloper = sourceUrl.host == 'developer.android.com';
  if (sourceUrl.scheme != 'https' ||
      sourceUrl.userInfo.isNotEmpty ||
      sourceUrl.fragment.isNotEmpty ||
      (!isGooglePlaySupport && !isAndroidDeveloper)) {
    throw FormatException(
      'Policy source must be an official Android HTTPS URL: $sourceUrl',
    );
  }
}

void _validateHash(String value, {required String field}) {
  if (!_hashPattern.hasMatch(value)) {
    throw FormatException('$field must be a lowercase SHA-256 hash.');
  }
}

void _validateOptionalString(
  String? value, {
  required String field,
  required int maximum,
}) {
  if (value != null) {
    _validateString(value, field: field, maximum: maximum);
  }
}

void _validateString(
  String value, {
  required String field,
  required int maximum,
  RegExp? pattern,
}) {
  if (value.isEmpty ||
      value.length > maximum ||
      value.trim() != value ||
      value.contains(RegExp(r'[\x00-\x08\x0B\x0C\x0E-\x1F\x7F]')) ||
      (pattern != null && !pattern.hasMatch(value))) {
    throw FormatException('$field is invalid.');
  }
}

Map<String, Object?> _strictMap(
  Object? value,
  Set<String> expectedKeys,
  String description,
) {
  if (value is! Map) {
    throw FormatException('$description must be an object.');
  }
  final json = <String, Object?>{};
  for (final entry in value.entries) {
    if (entry.key is! String) {
      throw FormatException('$description contains a non-string field.');
    }
    json[entry.key! as String] = entry.value;
  }
  if (json.keys.toSet().length != expectedKeys.length ||
      !json.keys.toSet().containsAll(expectedKeys)) {
    throw FormatException('$description contains missing or unknown fields.');
  }
  return json;
}

String _requiredString(
  Map<String, Object?> json,
  String field, {
  required int maximum,
  RegExp? pattern,
}) {
  final value = json[field];
  if (value is! String) {
    throw FormatException('$field must be a string.');
  }
  _validateString(value, field: field, maximum: maximum, pattern: pattern);
  return value;
}

List<String> _stringList(
  Object? value, {
  required String field,
  required int maximum,
}) {
  if (value is! List || value.isEmpty || value.length > maximum) {
    throw FormatException('$field must be a non-empty bounded array.');
  }
  final strings = <String>[];
  for (final item in value) {
    if (item is! String) {
      throw FormatException('$field must contain only strings.');
    }
    strings.add(item);
  }
  return List<String>.unmodifiable(strings);
}

void _validateEvidenceFields(
  List<String> evidenceFields, {
  Set<String>? availableEvidence,
}) {
  if (evidenceFields.isEmpty || evidenceFields.length > _maxEvidenceFields) {
    throw const FormatException('evidenceFields has an invalid length.');
  }
  final seen = <String>{};
  for (final field in evidenceFields) {
    _validateString(field, field: 'evidenceFields item', maximum: 256);
    if (!seen.add(field) ||
        !_isSupportedEvidenceReference(field) ||
        (availableEvidence != null && !availableEvidence.contains(field))) {
      throw FormatException('Unsupported policy evidence field: $field.');
    }
  }
}

bool _isSupportedEvidenceReference(String field) {
  if (policySnapshotEvidenceFields.contains(field) ||
      policySnapshotCheckIds.contains(field)) {
    return true;
  }
  for (final checkId in policySnapshotCheckIds) {
    if (field == 'checks.$checkId' || field == 'checks.$checkId.status') {
      return true;
    }
  }
  return false;
}

Set<String> _availableEvidenceReferences(Map<String, Object?> snapshot) {
  final available = <String>{};
  for (final field in policySnapshotEvidenceFields) {
    if (snapshot.containsKey(field)) available.add(field);
  }
  final checks = snapshot['checks'];
  if (checks is List) {
    for (final check in checks) {
      if (check is! Map || check['checkId'] is! String) continue;
      final checkId = check['checkId']! as String;
      if (!policySnapshotCheckIds.contains(checkId)) continue;
      available.add(checkId);
      available.add('checks.$checkId');
      if (check.containsKey('status')) {
        available.add('checks.$checkId.status');
      }
    }
  }
  return available;
}

PolicyFindingStatus _parseStatus(Object? value) => switch (value) {
  'pass' => PolicyFindingStatus.pass,
  'warning' => PolicyFindingStatus.warning,
  'fail' => PolicyFindingStatus.fail,
  'not_applicable' => PolicyFindingStatus.notApplicable,
  _ => throw const FormatException('Unsupported policy finding status.'),
};

String _statusToJson(PolicyFindingStatus status) => switch (status) {
  PolicyFindingStatus.pass => 'pass',
  PolicyFindingStatus.warning => 'warning',
  PolicyFindingStatus.fail => 'fail',
  PolicyFindingStatus.notApplicable => 'not_applicable',
};

PolicyFindingSeverity _parseSeverity(Object? value) => switch (value) {
  'warning' => PolicyFindingSeverity.warning,
  'error' => PolicyFindingSeverity.error,
  _ => throw const FormatException('Unsupported policy finding severity.'),
};

void _validateUniqueRuleIds(List<PolicyFinding> findings) {
  final seen = <String>{};
  for (final finding in findings) {
    if (!seen.add(finding.ruleId)) {
      throw FormatException('Duplicate policy ruleId: ${finding.ruleId}.');
    }
  }
}

bool _listEquals<T>(List<T> left, List<T> right) {
  if (identical(left, right)) return true;
  if (left.length != right.length) return false;
  for (var index = 0; index < left.length; index++) {
    if (left[index] != right[index]) return false;
  }
  return true;
}
