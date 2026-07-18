import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:ready_to_ship_plugin_sdk/ready_to_ship_plugin_sdk.dart';

import '../redaction.dart';

final class PolicyAppSnapshot {
  PolicyAppSnapshot(Map<String, Object?> values)
    : _values = Map.unmodifiable({'schemaVersion': '1.0.0', ...values});

  final Map<String, Object?> _values;

  Map<String, Object?> toJson() => Map.of(_values);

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

PolicyAppSnapshot buildPolicyAppSnapshot({
  required List<CheckResult> results,
  required Iterable<String> secretValues,
}) {
  final values = <String, Object?>{
    'checks':
        results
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
  for (final result in results) {
    final allowedFields = _allowedMetadata[result.checkId];
    if (allowedFields == null) continue;
    for (final field in allowedFields) {
      if (result.metadata.containsKey(field)) {
        values[field] = _redactValue(result.metadata[field], secretValues);
      }
    }
  }
  return PolicyAppSnapshot(values);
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
