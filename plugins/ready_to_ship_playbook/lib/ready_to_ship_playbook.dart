library;

import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:ready_to_ship_plugin_sdk/ready_to_ship_plugin_sdk.dart';

final class PlaybookPlugin implements ReadyToShipPlugin {
  @override
  PluginManifest get manifest => const PluginManifest(
    id: 'playbook',
    name: 'Optional production playbook profiles',
    version: '0.1.0',
    protocolVersion: protocolVersion,
    supportedPlatforms: {'android', 'ios'},
    requiresNetwork: false,
    checks: [
      CheckDefinition(
        id: 'playbook.firebase',
        title: 'Firebase production services',
        category: 'integrations',
        defaultWeight: 8,
      ),
      CheckDefinition(
        id: 'playbook.monetization',
        title: 'RevenueCat and AdMob setup',
        category: 'monetization',
        defaultWeight: 8,
      ),
      CheckDefinition(
        id: 'playbook.ci',
        title: 'CI/CD configuration',
        category: 'delivery',
        defaultWeight: 6,
      ),
      CheckDefinition(
        id: 'playbook.clean_architecture',
        title: 'Clean Architecture boundaries',
        category: 'architecture',
        defaultWeight: 4,
      ),
      CheckDefinition(
        id: 'playbook.performance',
        title: 'Performance profiling evidence',
        category: 'quality',
        defaultWeight: 6,
      ),
      CheckDefinition(
        id: 'playbook.launch',
        title: 'Branding and launch evidence',
        category: 'launch',
        defaultWeight: 4,
      ),
    ],
  );

  @override
  Future<List<CheckResult>> check(CheckRequest request) async {
    final profiles = ((request.configuration['profiles'] as List?) ?? const [])
        .cast<String>()
        .toSet();
    final pubspecFile = File(p.join(request.projectRoot, 'pubspec.yaml'));
    final pubspec = pubspecFile.existsSync()
        ? pubspecFile.readAsStringSync()
        : '';
    final results = <CheckResult>[];
    results.add(
      profiles.contains('firebase')
          ? _firebase(request, pubspec)
          : _skip('playbook.firebase', 'Firebase profile is not enabled.'),
    );
    results.add(
      profiles.contains('monetization')
          ? _monetization(request, pubspec)
          : _skip(
              'playbook.monetization',
              'Monetization profile is not enabled.',
            ),
    );
    results.add(
      profiles.contains('ci')
          ? _ci(request)
          : _skip('playbook.ci', 'CI profile is not enabled.'),
    );
    results.add(
      profiles.contains('clean_architecture')
          ? _architecture(request)
          : _skip(
              'playbook.clean_architecture',
              'Clean Architecture profile is not enabled.',
            ),
    );
    results.add(
      profiles.contains('performance')
          ? _attestation(request, 'playbook.performance')
          : _skip(
              'playbook.performance',
              'Performance profile is not enabled.',
            ),
    );
    results.add(
      profiles.contains('launch')
          ? _attestation(request, 'playbook.launch')
          : _skip('playbook.launch', 'Launch profile is not enabled.'),
    );
    return results;
  }

  CheckResult _firebase(CheckRequest request, String pubspec) {
    const packages = [
      'firebase_core',
      'firebase_auth',
      'firebase_analytics',
      'firebase_crashlytics',
      'firebase_app_check',
    ];
    final missing = packages
        .where(
          (package) =>
              !RegExp('^\\s*$package:', multiLine: true).hasMatch(pubspec),
        )
        .toList();
    if (request.platforms.contains('android') &&
        !File(
          p.join(request.projectRoot, 'android/app/google-services.json'),
        ).existsSync()) {
      missing.add('android/google-services.json');
    }
    if (request.platforms.contains('ios') &&
        !File(
          p.join(request.projectRoot, 'ios/Runner/GoogleService-Info.plist'),
        ).existsSync()) {
      missing.add('ios/GoogleService-Info.plist');
    }
    return CheckResult(
      checkId: 'playbook.firebase',
      status: missing.isEmpty ? CheckStatus.pass : CheckStatus.fail,
      summary: missing.isEmpty
          ? 'Firebase core, Auth, Analytics, Crashlytics, and App Check are declared.'
          : '${missing.length} Firebase requirement(s) are missing.',
      evidence: missing,
      remediation: missing.isEmpty
          ? null
          : 'Configure the missing Firebase packages/platform files and verify production projects and App Check enforcement.',
    );
  }

  CheckResult _monetization(CheckRequest request, String pubspec) {
    final features =
        ((request.configuration['monetizationFeatures'] as List?) ??
                const ['revenuecat', 'admob'])
            .cast<String>();
    final missing = <String>[];
    if (features.contains('revenuecat') &&
        !RegExp(r'^\s*purchases_flutter:', multiLine: true).hasMatch(pubspec)) {
      missing.add('purchases_flutter');
    }
    if (features.contains('admob') &&
        !RegExp(r'^\s*google_mobile_ads:', multiLine: true).hasMatch(pubspec)) {
      missing.add('google_mobile_ads');
    }
    return CheckResult(
      checkId: 'playbook.monetization',
      status: missing.isEmpty ? CheckStatus.pass : CheckStatus.fail,
      summary: missing.isEmpty
          ? 'Selected monetization SDKs are declared.'
          : 'Missing monetization packages: ${missing.join(', ')}.',
      evidence: missing,
      remediation: missing.isEmpty
          ? null
          : 'Add and configure the selected SDKs; store-product setup remains a versioned manual attestation.',
    );
  }

  CheckResult _ci(CheckRequest request) {
    final candidates = [
      '.circleci/config.yml',
      'codemagic.yaml',
      '.github/workflows',
      'bitrise.yml',
    ];
    final found = candidates
        .where(
          (candidate) =>
              FileSystemEntity.typeSync(
                p.join(request.projectRoot, candidate),
              ) !=
              FileSystemEntityType.notFound,
        )
        .toList();
    return CheckResult(
      checkId: 'playbook.ci',
      status: found.isEmpty ? CheckStatus.fail : CheckStatus.pass,
      summary: found.isEmpty
          ? 'No supported CI configuration found.'
          : 'CI configuration found.',
      evidence: found,
      remediation: found.isEmpty
          ? 'Add CircleCI, GitHub Actions, Codemagic, Bitrise, or another reviewed pipeline.'
          : null,
    );
  }

  CheckResult _architecture(CheckRequest request) {
    final expected = ['lib/domain', 'lib/data', 'lib/presentation'];
    final missing = expected
        .where(
          (directory) =>
              !Directory(p.join(request.projectRoot, directory)).existsSync(),
        )
        .toList();
    return CheckResult(
      checkId: 'playbook.clean_architecture',
      status: missing.isEmpty ? CheckStatus.pass : CheckStatus.warning,
      summary: missing.isEmpty
          ? 'Domain, data, and presentation boundaries are present.'
          : 'Conventional Clean Architecture boundaries were not all detected.',
      evidence: missing,
      remediation: missing.isEmpty
          ? null
          : 'Configure a project-specific architecture plugin if your folder conventions differ.',
    );
  }

  CheckResult _attestation(CheckRequest request, String id) {
    final attestations =
        ((request.configuration['attestations'] as Map?) ?? const {})
            .cast<String, Object?>();
    final item = attestations[id];
    final valid =
        item is Map<Object?, Object?> &&
        item['status'] == 'complete' &&
        (item['evidence'] as String? ?? '').isNotEmpty;
    return CheckResult(
      checkId: id,
      status: valid ? CheckStatus.pass : CheckStatus.manual,
      summary: valid ? 'Evidence recorded.' : 'Versioned evidence is required.',
      evidence: valid ? [item['evidence']! as String] : const [],
      remediation: valid
          ? null
          : 'Record completion status and an evidence URL or note in project attestations.',
    );
  }

  CheckResult _skip(String id, String summary) =>
      CheckResult(checkId: id, status: CheckStatus.skipped, summary: summary);
}
