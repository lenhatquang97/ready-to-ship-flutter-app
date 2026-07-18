import 'dart:convert';
import 'dart:io';

import 'config.dart';

int acceptPolicyProposal(
  String root,
  String proposalId, {
  required StringSink out,
  required StringSink err,
  DateTime Function() now = DateTime.now,
}) {
  try {
    final configFile = File('$root/.ready_to_ship.yaml');
    final proposalFile = File(
      '$root/.dart_tool/ready_to_ship/policy_proposals.json',
    );
    if (!configFile.existsSync() || !proposalFile.existsSync()) {
      throw const FormatException(
        'Missing configuration or policy proposal cache.',
      );
    }
    final config = ProjectConfig.fromYaml(configFile.readAsStringSync());
    final cache = (jsonDecode(proposalFile.readAsStringSync()) as Map)
        .cast<String, Object?>();
    final proposals = (cache['proposals']! as List<Object?>)
        .cast<Map<Object?, Object?>>();
    final matches = proposals.where((proposal) => proposal['id'] == proposalId);
    if (matches.length != 1) {
      throw FormatException('Unknown policy proposal $proposalId.');
    }
    final proposal = matches.single.cast<String, Object?>();
    if (proposal['status'] != 'advisory') {
      throw FormatException('Policy proposal $proposalId is not advisory.');
    }
    final accepted = <String, Object?>{
      for (final key in [
        'id',
        'title',
        'sourceUrl',
        'retrievedAt',
        'contentHash',
        'rule',
      ])
        if (proposal.containsKey(key)) key: proposal[key],
      'status': 'accepted',
      'acceptedAt': now().toUtc().toIso8601String(),
    };
    final updated = ProjectConfig(
      threshold: config.threshold,
      platforms: config.platforms,
      networkAllowed: config.networkAllowed,
      weightOverrides: config.weightOverrides,
      plugins: config.plugins,
      attestations: config.attestations,
      acceptedPolicies: [
        ...config.acceptedPolicies.where(
          (policy) => policy['id'] != proposalId,
        ),
        accepted,
      ],
    );
    configFile.writeAsStringSync(
      const JsonEncoder.withIndent('  ').convert(updated.toJson()),
    );
    out.writeln('Accepted policy proposal $proposalId.');
    return 0;
  } on Object catch (error) {
    err.writeln('Error: $error');
    return 2;
  }
}
