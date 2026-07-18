import 'dart:async';
import 'dart:io';

import 'package:ready_to_ship_plugin_sdk/ready_to_ship_plugin_sdk.dart';

import 'config.dart';
import 'plugin_client.dart';
import 'redaction.dart';
import 'scoring.dart';

final class DoctorService {
  Future<DoctorReport> run({
    required String projectRoot,
    required ProjectConfig config,
    required Map<String, PluginClient> clients,
    required bool offline,
    Iterable<String> secretValues = const [],
  }) async {
    final definitions = <CheckDefinition>[];
    final results = <CheckResult>[];
    final diagnostics = <String>[];
    final futures = <Future<void>>[];

    for (final pluginConfig in config.plugins) {
      final client = clients[pluginConfig.id];
      if (client == null) {
        diagnostics.add(
          'Plugin ${pluginConfig.id} is configured but unavailable.',
        );
        continue;
      }
      final manifest = client.manifest;
      definitions.addAll(manifest.checks);
      if (manifest.protocolVersion != protocolVersion) {
        diagnostics.add(
          'Plugin ${manifest.id} uses unsupported protocol '
          '${manifest.protocolVersion}.',
        );
        continue;
      }
      if (manifest.requiresNetwork && (offline || !config.networkAllowed)) {
        results.addAll(
          manifest.checks.map(
            (check) => CheckResult(
              checkId: check.id,
              status: CheckStatus.skipped,
              summary: offline
                  ? 'Skipped because offline mode is enabled.'
                  : 'Skipped because project policy disallows network access.',
            ),
          ),
        );
        continue;
      }
      futures.add(
        _runPlugin(
          client: client,
          manifest: manifest,
          pluginConfig: pluginConfig,
          config: config,
          projectRoot: projectRoot,
          offline: offline,
          results: results,
          diagnostics: diagnostics,
          secretValues: secretValues,
        ),
      );
    }
    await Future.wait(futures);
    return calculateReport(
      definitions: definitions,
      results: results,
      threshold: config.threshold,
      weightOverrides: config.weightOverrides,
      diagnostics: diagnostics,
    );
  }

  Future<void> _runPlugin({
    required PluginClient client,
    required PluginManifest manifest,
    required PluginConfig pluginConfig,
    required ProjectConfig config,
    required String projectRoot,
    required bool offline,
    required List<CheckResult> results,
    required List<String> diagnostics,
    required Iterable<String> secretValues,
  }) async {
    try {
      final pluginResults = await client
          .check(
            CheckRequest(
              protocolVersion: protocolVersion,
              projectRoot: projectRoot,
              platforms: config.platforms,
              offline: offline,
              configuration: {
                ...pluginConfig.configuration,
                'attestations': config.attestations,
                'acceptedPolicies': config.acceptedPolicies,
              },
              environment: {
                if (Platform.environment.containsKey('OPENAI_API_KEY'))
                  'OPENAI_API_KEY': 'available',
              },
            ),
          )
          .timeout(const Duration(minutes: 5));
      results.addAll(pluginResults);
    } on Object catch (error) {
      diagnostics.add(
        redactSecrets('Plugin ${manifest.id} failed: $error', secretValues),
      );
    }
  }
}
