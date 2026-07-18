import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:ready_to_ship_plugin_sdk/ready_to_ship_plugin_sdk.dart';
import 'package:ready_to_ship_policy_intelligence/ready_to_ship_policy_intelligence.dart';
import 'package:test/test.dart';

void main() {
  group('PolicyArtifact', () {
    test(
      'accepts only official Android HTTPS sources with a matching hash',
      () {
        final artifact = policyArtifact();

        expect(artifact.sourceUrl.host, 'support.google.com');
        expect(artifact.contentHash, hasLength(64));
        expect(
          () => policyArtifact(
            sourceUrl: Uri.parse('https://developer.apple.com/policy'),
          ),
          throwsFormatException,
        );
        expect(
          () => policyArtifact(contentHash: '0' * 64),
          throwsFormatException,
        );
      },
    );
  });

  group('PolicyAnalysis.parseStrict', () {
    test('parses every supported finding status', () {
      final artifact = policyArtifact();

      for (final status in const [
        'pass',
        'warning',
        'fail',
        'not_applicable',
      ]) {
        final analysis = PolicyAnalysis.parseStrict(
          analysisJson(artifact, status: status),
          artifact: artifact,
          snapshot: appSnapshot,
        );

        expect(analysis.findings.single.status.name, camelStatus(status));
      }
    });

    test('rejects unknown top-level and finding fields', () {
      final artifact = policyArtifact();
      final topLevel = analysisJson(artifact)..['verdict'] = 'ready';
      final finding = analysisJson(artifact);
      (finding['findings']! as List).single['weight'] = 100;

      expect(
        () => PolicyAnalysis.parseStrict(
          topLevel,
          artifact: artifact,
          snapshot: appSnapshot,
        ),
        throwsFormatException,
      );
      expect(
        () => PolicyAnalysis.parseStrict(
          finding,
          artifact: artifact,
          snapshot: appSnapshot,
        ),
        throwsFormatException,
      );
    });

    test('rejects duplicate rule IDs', () {
      final artifact = policyArtifact();
      final json = analysisJson(artifact);
      (json['findings']! as List).add(
        Map<String, Object?>.from(
          (json['findings']! as List).single as Map<String, Object?>,
        ),
      );

      expect(
        () => PolicyAnalysis.parseStrict(
          json,
          artifact: artifact,
          snapshot: appSnapshot,
        ),
        throwsFormatException,
      );
    });

    test('rejects source URL and content hash citation mismatches', () {
      final artifact = policyArtifact();
      final badUrl = analysisJson(artifact);
      (badUrl['findings']! as List).single['sourceUrl'] =
          'https://developer.android.com/policy';
      final badHash = analysisJson(artifact);
      (badHash['findings']! as List).single['contentHash'] = 'f' * 64;

      expect(
        () => PolicyAnalysis.parseStrict(
          badUrl,
          artifact: artifact,
          snapshot: appSnapshot,
        ),
        throwsFormatException,
      );
      expect(
        () => PolicyAnalysis.parseStrict(
          badHash,
          artifact: artifact,
          snapshot: appSnapshot,
        ),
        throwsFormatException,
      );
    });

    test('rejects unsupported or unavailable snapshot evidence fields', () {
      final artifact = policyArtifact();
      final unsupported = analysisJson(artifact);
      (unsupported['findings']! as List).single['evidenceFields'] = [
        'sourceCode',
      ];
      final unavailable = analysisJson(artifact);
      (unavailable['findings']! as List).single['evidenceFields'] = [
        'applicationId',
      ];

      expect(
        () => PolicyAnalysis.parseStrict(
          unsupported,
          artifact: artifact,
          snapshot: appSnapshot,
        ),
        throwsFormatException,
      );
      expect(
        () => PolicyAnalysis.parseStrict(
          unavailable,
          artifact: artifact,
          snapshot: appSnapshot,
        ),
        throwsFormatException,
      );
    });

    test('defensively freezes parsed findings and evidence', () {
      final artifact = policyArtifact();
      final json = analysisJson(artifact);
      final analysis = PolicyAnalysis.parseStrict(
        json,
        artifact: artifact,
        snapshot: appSnapshot,
      );

      (json['findings']! as List).clear();

      expect(analysis.findings, hasLength(1));
      expect(() => analysis.findings.clear(), throwsUnsupportedError);
      expect(
        () => analysis.findings.single.evidenceFields.add('targetApi'),
        throwsUnsupportedError,
      );
    });
  });

  group('aggregatePolicyStatus', () {
    test('uses deterministic fail, warning, pass, and skipped precedence', () {
      expect(
        aggregatePolicyStatus([
          finding(status: PolicyFindingStatus.pass),
          finding(status: PolicyFindingStatus.warning),
        ]),
        CheckStatus.warning,
      );
      expect(
        aggregatePolicyStatus([
          finding(status: PolicyFindingStatus.warning),
          finding(status: PolicyFindingStatus.fail),
          finding(status: PolicyFindingStatus.pass),
        ]),
        CheckStatus.fail,
      );
      expect(
        aggregatePolicyStatus([
          finding(status: PolicyFindingStatus.pass),
          finding(status: PolicyFindingStatus.notApplicable),
        ]),
        CheckStatus.pass,
      );
      expect(
        aggregatePolicyStatus([
          finding(status: PolicyFindingStatus.notApplicable),
        ]),
        CheckStatus.skipped,
      );
      expect(aggregatePolicyStatus(const []), CheckStatus.skipped);
    });
  });

  group('PolicyCacheKey', () {
    test('is immutable, serializable, and copyWith changes exact identity', () {
      final key = PolicyCacheKey(
        schemaVersion: '1.0.0',
        sourceUrl:
            'https://support.google.com/googleplay/android-developer/topic/9858052',
        contentHash: 'policy-hash',
        snapshotHash: 'snapshot-hash',
        model: 'gpt-5-mini',
        promptVersion: '1.0.0',
      );

      expect(PolicyCacheKey.parseStrict(key.toJson()), key);
      expect(key.copyWith(), key);
      expect(key.copyWith(model: 'different'), isNot(key));
      expect(key.copyWith(model: 'different').model, 'different');

      final unknown = key.toJson()..['apiKey'] = 'must-not-be-stored';
      expect(() => PolicyCacheKey.parseStrict(unknown), throwsFormatException);
    });
  });
}

const policyContent = 'Apps must meet the current target API requirement.';

final appSnapshot = <String, Object?>{
  'schemaVersion': '1.0.0',
  'targetApi': 35,
  'checks': [
    {'checkId': 'android.target_api', 'status': 'pass'},
  ],
};

PolicyArtifact policyArtifact({
  Uri? sourceUrl,
  String? contentHash,
}) => PolicyArtifact(
  sourceUrl:
      sourceUrl ??
      Uri.parse(
        'https://support.google.com/googleplay/android-developer/topic/9858052',
      ),
  retrievedAt: DateTime.utc(2026, 7, 18),
  contentHash:
      contentHash ?? sha256.convert(utf8.encode(policyContent)).toString(),
  content: policyContent,
  etag: '"policy-v1"',
);

Map<String, Object?> analysisJson(
  PolicyArtifact artifact, {
  String status = 'pass',
}) => <String, Object?>{
  'findings': [
    <String, Object?>{
      'ruleId': 'google_play.target_api',
      'title': 'Target API requirement',
      'status': status,
      'severity': status == 'fail' ? 'error' : 'warning',
      'reason': 'The supplied target API is evaluated against the policy.',
      'evidenceFields': ['targetApi', 'android.target_api'],
      'remediation': 'Update the Android target API when required.',
      'sourceUrl': artifact.sourceUrl.toString(),
      'contentHash': artifact.contentHash,
      'policyReference': 'Target API level requirements',
    },
  ],
};

PolicyFinding finding({required PolicyFindingStatus status}) => PolicyFinding(
  ruleId: 'google_play.${status.name}',
  title: 'Policy finding',
  status: status,
  severity: status == PolicyFindingStatus.fail
      ? PolicyFindingSeverity.error
      : PolicyFindingSeverity.warning,
  reason: 'Reason',
  evidenceFields: const ['targetApi'],
  remediation: 'Remediation',
  sourceUrl: Uri.parse(
    'https://support.google.com/googleplay/android-developer/topic/9858052',
  ),
  contentHash: sha256.convert(utf8.encode(policyContent)).toString(),
  policyReference: 'Reference',
);

String camelStatus(String status) =>
    status == 'not_applicable' ? 'notApplicable' : status;
