library;

import 'dart:io';

import 'package:ready_to_ship_plugin_sdk/ready_to_ship_plugin_sdk.dart';

final class ManualReleasePlugin implements ReadyToShipPlugin {
  ManualReleasePlugin({DateTime Function()? now}) : now = now ?? DateTime.now;

  final DateTime Function() now;

  @override
  PluginManifest get manifest => const PluginManifest(
    id: 'manual_release',
    name: 'Manual release attestations',
    version: '0.1.0',
    protocolVersion: protocolVersion,
    supportedPlatforms: {'android', 'ios'},
    requiresNetwork: false,
    checks: [
      CheckDefinition(
        id: 'manual.privacy_policy',
        title: 'Privacy policy published',
        category: 'store',
        defaultWeight: 8,
      ),
      CheckDefinition(
        id: 'manual.terms',
        title: 'Terms published',
        category: 'store',
        defaultWeight: 4,
      ),
      CheckDefinition(
        id: 'manual.support_contact',
        title: 'Support contact verified',
        category: 'store',
        defaultWeight: 4,
      ),
      CheckDefinition(
        id: 'manual.store_assets',
        title: 'Store assets prepared',
        category: 'store',
        defaultWeight: 6,
      ),
      CheckDefinition(
        id: 'manual.android_closed_testing',
        title: 'Android closed testing complete',
        category: 'testing',
        defaultWeight: 8,
      ),
      CheckDefinition(
        id: 'manual.ios_review_readiness',
        title: 'iOS review readiness confirmed',
        category: 'testing',
        defaultWeight: 6,
      ),
      CheckDefinition(
        id: 'manual.regression_testing',
        title: 'Manual regression testing complete',
        category: 'testing',
        defaultWeight: 8,
      ),
    ],
  );

  @override
  Future<List<CheckResult>> check(CheckRequest request) async {
    final pubspec = File('${request.projectRoot}/pubspec.yaml');
    final source = pubspec.existsSync() ? pubspec.readAsStringSync() : '';
    final version = RegExp(
      r'^version:\s*([^\s]+)',
      multiLine: true,
    ).firstMatch(source)?.group(1);
    final attestations =
        ((request.configuration['attestations'] as Map?) ?? const {})
            .cast<String, Object?>();
    return manifest.checks.map((definition) {
      final raw = attestations[definition.id];
      if (raw is! Map<Object?, Object?>) {
        return _pending(definition.id, 'No attestation has been recorded.');
      }
      final attestation = raw.cast<String, Object?>();
      final reviewedAt = DateTime.tryParse(
        attestation['reviewedAt'] as String? ?? '',
      );
      final evidence = attestation['evidence'] as String? ?? '';
      final versionMatches =
          version != null && attestation['appVersion'] == version;
      final recent =
          reviewedAt != null &&
          now().toUtc().difference(reviewedAt.toUtc()).inDays <= 180;
      final complete =
          attestation['status'] == 'complete' &&
          evidence.trim().isNotEmpty &&
          versionMatches &&
          recent;
      return CheckResult(
        checkId: definition.id,
        status: complete ? CheckStatus.pass : CheckStatus.manual,
        summary: complete
            ? 'Attested for app version $version.'
            : 'Attestation is incomplete, stale, or belongs to another app version.',
        evidence: evidence.isEmpty ? const [] : [evidence],
        remediation: complete
            ? null
            : 'Record status, evidence URL/note, review date, and current app version in .ready_to_ship.yaml.',
      );
    }).toList();
  }

  CheckResult _pending(String id, String summary) => CheckResult(
    checkId: id,
    status: CheckStatus.manual,
    summary: summary,
    remediation:
        'Add a versioned attestation with evidence to .ready_to_ship.yaml.',
  );
}
