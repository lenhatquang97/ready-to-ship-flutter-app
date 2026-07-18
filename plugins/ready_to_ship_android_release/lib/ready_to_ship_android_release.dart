library;

import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:ready_to_ship_plugin_sdk/ready_to_ship_plugin_sdk.dart';

final class AndroidReleasePlugin implements ReadyToShipPlugin {
  @override
  PluginManifest get manifest => const PluginManifest(
    id: 'android_release',
    name: 'Android release readiness',
    version: '0.1.0',
    protocolVersion: protocolVersion,
    supportedPlatforms: {'android'},
    requiresNetwork: false,
    checks: [
      CheckDefinition(
        id: 'android.application_id',
        title: 'Production application ID',
        category: 'android',
        defaultWeight: 8,
        critical: true,
      ),
      CheckDefinition(
        id: 'android.signing',
        title: 'Release signing configured',
        category: 'android',
        defaultWeight: 10,
        critical: true,
      ),
      CheckDefinition(
        id: 'android.target_api',
        title: 'Target API policy',
        category: 'android',
        defaultWeight: 8,
        critical: true,
      ),
      CheckDefinition(
        id: 'android.network_security',
        title: 'Network security posture',
        category: 'security',
        defaultWeight: 6,
      ),
      CheckDefinition(
        id: 'android.permission_disclosures',
        title: 'Permission disclosures',
        category: 'privacy',
        defaultWeight: 5,
      ),
      CheckDefinition(
        id: 'android.exported_components',
        title: 'Exported components reviewed',
        category: 'security',
        defaultWeight: 4,
      ),
    ],
  );

  @override
  Future<List<CheckResult>> check(CheckRequest request) async {
    if (!request.platforms.contains('android')) {
      return _allSkipped('Android is not selected.');
    }
    final gradle = _firstExisting([
      p.join(request.projectRoot, 'android/app/build.gradle.kts'),
      p.join(request.projectRoot, 'android/app/build.gradle'),
    ]);
    final manifestFile = File(
      p.join(request.projectRoot, 'android/app/src/main/AndroidManifest.xml'),
    );
    if (gradle == null || !manifestFile.existsSync()) {
      return _allFailed('Android release files are missing.');
    }
    final build = gradle.readAsStringSync();
    final manifest = manifestFile.readAsStringSync();
    final applicationId = RegExp(
      r'''applicationId\s*(?:=\s*)?["']([^"']+)["']''',
    ).firstMatch(build)?.group(1);
    final target = RegExp(
      r'targetSdk(?:Version)?\s*(?:=\s*)?(\d+)',
    ).firstMatch(build)?.group(1);
    final targetApi = int.tryParse(target ?? '');
    final minimum = _acceptedMinimum(request.configuration) ?? 35;
    final usesDebugSigning = RegExp(
      r'''signingConfig[^\n]*(?:debug|getByName\(["']debug)''',
      caseSensitive: false,
    ).hasMatch(build);
    final hasReleaseSigning =
        RegExp(r'signingConfig', caseSensitive: false).hasMatch(build) &&
        !usesDebugSigning;
    final permissions = RegExp(
      r'''uses-permission[^>]+android:name=["']([^"']+)''',
    ).allMatches(manifest).map((match) => match.group(1)!).toList();
    final dangerous = permissions.where(_dangerousPermissions.contains).toList()
      ..sort();
    final disclosures =
        ((request.configuration['permissionDisclosures'] as List?) ?? const [])
            .cast<String>();
    final undisclosed =
        dangerous
            .where((permission) => !disclosures.contains(permission))
            .toList()
          ..sort();
    final cleartextTrafficEnabled = manifest.contains(
      'usesCleartextTraffic="true"',
    );
    final exported = RegExp(
      r'''<(?:activity|service|receiver|provider)[^>]+android:exported=["']true["']''',
    ).allMatches(manifest).length;
    return [
      CheckResult(
        checkId: 'android.application_id',
        status: applicationId != null && !applicationId.contains('com.example')
            ? CheckStatus.pass
            : CheckStatus.fail,
        summary: applicationId == null
            ? 'No application ID found.'
            : 'Application ID: $applicationId',
        remediation:
            'Use the permanent production application ID; it cannot be changed after publishing.',
        metadata: {'applicationId': applicationId},
      ),
      CheckResult(
        checkId: 'android.signing',
        status: hasReleaseSigning ? CheckStatus.pass : CheckStatus.fail,
        summary: usesDebugSigning
            ? 'Release uses debug signing.'
            : hasReleaseSigning
            ? 'A non-debug signing configuration is referenced.'
            : 'No release signing configuration found.',
        remediation:
            'Configure a protected upload key for the release build without committing credentials.',
        metadata: {'releaseSigningPresent': hasReleaseSigning},
      ),
      CheckResult(
        checkId: 'android.target_api',
        status: targetApi != null && targetApi >= minimum
            ? CheckStatus.pass
            : CheckStatus.fail,
        summary:
            'Target API is ${targetApi ?? 'unknown'}; accepted minimum is $minimum.',
        remediation:
            'Update targetSdk and verify behavior changes before release.',
        metadata: {'targetApi': targetApi, 'acceptedMinimum': minimum},
      ),
      CheckResult(
        checkId: 'android.network_security',
        status: cleartextTrafficEnabled ? CheckStatus.fail : CheckStatus.pass,
        summary: cleartextTrafficEnabled
            ? 'Cleartext traffic is globally enabled.'
            : 'No global cleartext opt-in found.',
        remediation:
            'Disable global cleartext traffic or scope exceptions in a network security config.',
        metadata: {'cleartextTrafficEnabled': cleartextTrafficEnabled},
      ),
      CheckResult(
        checkId: 'android.permission_disclosures',
        status: undisclosed.isEmpty ? CheckStatus.pass : CheckStatus.warning,
        summary: undisclosed.isEmpty
            ? 'Dangerous permissions have matching project disclosures.'
            : '${undisclosed.length} dangerous permission(s) need disclosure evidence.',
        evidence: undisclosed,
        remediation:
            'List disclosed permissions in this plugin configuration after updating the privacy policy and store form.',
        metadata: {
          'declaredDangerousPermissions': dangerous,
          'undisclosedPermissions': undisclosed,
        },
      ),
      CheckResult(
        checkId: 'android.exported_components',
        status: exported == 0 ? CheckStatus.pass : CheckStatus.warning,
        summary: exported == 0
            ? 'No explicitly exported components found.'
            : '$exported exported component(s) require review.',
        remediation:
            'Confirm every exported component requires external access and enforces appropriate permissions.',
        metadata: {'exportedComponentCount': exported},
      ),
    ];
  }

  int? _acceptedMinimum(Map<String, Object?> configuration) {
    final policies = ((configuration['acceptedPolicies'] as List?) ?? const [])
        .cast<Map<Object?, Object?>>();
    for (final policy in policies) {
      if (policy['status'] == 'accepted' && policy['rule'] is Map) {
        final rule = policy['rule']! as Map<Object?, Object?>;
        if (rule['checkId'] == 'android.target_api') {
          return (rule['minimum'] as num).toInt();
        }
      }
    }
    return null;
  }

  List<CheckResult> _allSkipped(String summary) => manifest.checks
      .map(
        (check) => CheckResult(
          checkId: check.id,
          status: CheckStatus.skipped,
          summary: summary,
        ),
      )
      .toList();
  List<CheckResult> _allFailed(String summary) => manifest.checks
      .map(
        (check) => CheckResult(
          checkId: check.id,
          status: CheckStatus.fail,
          summary: summary,
        ),
      )
      .toList();
}

File? _firstExisting(List<String> paths) {
  for (final path in paths) {
    final file = File(path);
    if (file.existsSync()) return file;
  }
  return null;
}

const _dangerousPermissions = {
  'android.permission.CAMERA',
  'android.permission.RECORD_AUDIO',
  'android.permission.ACCESS_FINE_LOCATION',
  'android.permission.READ_CONTACTS',
  'android.permission.READ_MEDIA_IMAGES',
};
