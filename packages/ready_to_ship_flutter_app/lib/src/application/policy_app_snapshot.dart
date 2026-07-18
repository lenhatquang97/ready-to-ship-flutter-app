import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:ready_to_ship_plugin_sdk/ready_to_ship_plugin_sdk.dart';

import '../redaction.dart';

final class PolicyAppSnapshot {
  PolicyAppSnapshot(Map<String, Object?> values)
    : _values = _freezeMap({'schemaVersion': '1.0.0', ...values});

  final Map<String, Object?> _values;

  Map<String, Object?> toJson() => _copyMap(_values);

  String get canonicalJson => jsonEncode(_canonicalize(_values));

  String get sha256Hash =>
      sha256.convert(utf8.encode(canonicalJson)).toString();
}

const _allowedMetadata = <String, Set<String>>{
  'flutter.version': {'appVersion'},
  'android.application_id': {'applicationId'},
  'android.signing': {'releaseSigningPresent'},
  'android.target_api': {'targetApi', 'acceptedMinimum'},
  'android.network_security': {'cleartextTrafficEnabled'},
  'android.permission_disclosures': {
    'declaredDangerousPermissions',
    'undisclosedPermissions',
  },
  'android.exported_components': {'exportedComponentCount'},
};

const _allowedCheckIds = <String>{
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

const _maxAppVersionLength = 64;
const _maxApplicationIdLength = 255;
const _maxSdkLevel = 1000;
const _maxExportedComponentCount = 100000;
const _maxPermissionCount = 64;
const _maxPermissionLength = 128;
final _appVersionPattern = RegExp(
  r'^(?:0|[1-9]\d*)\.(?:0|[1-9]\d*)\.(?:0|[1-9]\d*)\+(?:0|[1-9]\d*)$',
);
final _applicationIdPattern = RegExp(
  r'^[A-Za-z][A-Za-z0-9_]*(?:\.[A-Za-z][A-Za-z0-9_]*)+$',
);
final _permissionPattern = RegExp(r'^android\.permission\.[A-Z0-9_]+$');

PolicyAppSnapshot buildPolicyAppSnapshot({
  required List<CheckResult> results,
  required Iterable<String> secretValues,
}) {
  final normalizedSecrets = _normalizeSecrets(secretValues);
  final checkIdCounts = <String, int>{};
  for (final result in results) {
    if (_allowedCheckIds.contains(result.checkId)) {
      checkIdCounts.update(
        result.checkId,
        (count) => count + 1,
        ifAbsent: () => 1,
      );
    }
  }
  final selectedResults = results
      .where((result) => checkIdCounts[result.checkId] == 1)
      .toList();
  final values = <String, Object?>{
    'checks':
        selectedResults
            .map(
              (result) => <String, Object?>{
                'checkId': result.checkId,
                'status': result.status.name,
              },
            )
            .toList()
          ..sort(
            (left, right) => (left['checkId']! as String).compareTo(
              right['checkId']! as String,
            ),
          ),
  };
  for (final result in selectedResults) {
    final allowedFields = _allowedMetadata[result.checkId];
    if (allowedFields == null) continue;
    for (final field in allowedFields) {
      if (result.metadata.containsKey(field)) {
        final value = _validateMetadata(field, result.metadata[field]);
        if (value != null) {
          values[field] = _redactValue(value, normalizedSecrets);
        }
      }
    }
  }
  return PolicyAppSnapshot(values);
}

List<String> _normalizeSecrets(Iterable<String> secretValues) {
  final normalized = secretValues.where((value) => value.isNotEmpty).toSet()
    ..remove('');
  return normalized.toList()..sort((left, right) {
    final byLength = right.length.compareTo(left.length);
    return byLength != 0 ? byLength : left.compareTo(right);
  });
}

Object? _validateMetadata(String field, Object? value) => switch (field) {
  'appVersion' => _validString(
    value,
    maxLength: _maxAppVersionLength,
    pattern: _appVersionPattern,
  ),
  'applicationId' => _validString(
    value,
    maxLength: _maxApplicationIdLength,
    pattern: _applicationIdPattern,
  ),
  'targetApi' ||
  'acceptedMinimum' => _validNonNegativeInt(value, maximum: _maxSdkLevel),
  'exportedComponentCount' => _validNonNegativeInt(
    value,
    maximum: _maxExportedComponentCount,
  ),
  'releaseSigningPresent' ||
  'cleartextTrafficEnabled' => value is bool ? value : null,
  'declaredDangerousPermissions' ||
  'undisclosedPermissions' => _validPermissions(value),
  _ => null,
};

String? _validString(
  Object? value, {
  required int maxLength,
  required RegExp pattern,
}) {
  if (value is! String ||
      value.length > maxLength ||
      !pattern.hasMatch(value)) {
    return null;
  }
  return value;
}

int? _validNonNegativeInt(Object? value, {required int maximum}) =>
    value is int && value >= 0 && value <= maximum ? value : null;

List<String>? _validPermissions(Object? value) {
  if (value is! List || value.length > _maxPermissionCount) return null;
  final permissions = <String>[];
  for (final permission in value) {
    if (permission is! String ||
        permission.length > _maxPermissionLength ||
        !_permissionPattern.hasMatch(permission)) {
      return null;
    }
    permissions.add(permission);
  }
  permissions.sort();
  return permissions;
}

Object? _redactValue(Object? value, Iterable<String> secretValues) {
  if (value is String) return redactSecrets(value, secretValues);
  if (value is List) {
    return value.map((element) => _redactValue(element, secretValues)).toList();
  }
  if (value is Map) {
    return {
      for (final entry in value.entries)
        entry.key.toString(): _redactValue(entry.value, secretValues),
    };
  }
  return value;
}

Object? _canonicalize(Object? value) {
  if (value is Map) {
    final entries =
        value.entries
            .map((entry) => MapEntry(entry.key.toString(), entry.value))
            .toList()
          ..sort((left, right) => left.key.compareTo(right.key));
    return {for (final entry in entries) entry.key: _canonicalize(entry.value)};
  }
  if (value is Iterable) {
    return value.map(_canonicalize).toList();
  }
  return value;
}

Map<String, Object?> _freezeMap(Map<String, Object?> value) =>
    Map<String, Object?>.unmodifiable({
      for (final entry in value.entries) entry.key: _freeze(entry.value),
    });

Object? _freeze(Object? value) {
  if (value is Map) {
    return Map<String, Object?>.unmodifiable({
      for (final entry in value.entries)
        entry.key.toString(): _freeze(entry.value),
    });
  }
  if (value is Iterable) {
    return List<Object?>.unmodifiable(value.map(_freeze));
  }
  return value;
}

Map<String, Object?> _copyMap(Map<String, Object?> value) => {
  for (final entry in value.entries) entry.key: _copy(entry.value),
};

Object? _copy(Object? value) {
  if (value is Map) {
    return {
      for (final entry in value.entries)
        entry.key.toString(): _copy(entry.value),
    };
  }
  if (value is Iterable) {
    return value.map(_copy).toList();
  }
  return value;
}
