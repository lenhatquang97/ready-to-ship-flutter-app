import 'dart:async';

import 'package:ready_to_ship_core/ready_to_ship_core.dart';
import 'package:ready_to_ship_plugin_sdk/ready_to_ship_plugin_sdk.dart';

import '../config.dart';
import '../plugin_client.dart';
import '../redaction.dart';
import 'cancellation_token.dart';
import 'policy_app_snapshot.dart';

final class StreamingDoctorRun implements DoctorRun {
  StreamingDoctorRun({
    required this.config,
    required this.clients,
    this.secretValues = const [],
  });

  final ProjectConfig config;
  final Map<String, PluginClient> clients;
  final Iterable<String> secretValues;
  CancellationToken _token = CancellationToken();

  @override
  Stream<DoctorRunEvent> execute(DoctorRunRequest request) {
    _token = CancellationToken();
    final controller = StreamController<DoctorRunEvent>();
    unawaited(_execute(request, controller));
    return controller.stream;
  }

  Future<void> _execute(
    DoctorRunRequest request,
    StreamController<DoctorRunEvent> controller,
  ) async {
    final definitions = <CheckDefinition>[];
    final results = <CheckResult>[];
    final diagnostics = <String>[];
    controller.add(DoctorRunStarted(config.plugins.map((p) => p.id).toList()));
    PluginConfig? policyConfig;
    for (final pluginConfig in config.plugins) {
      if (pluginConfig.id == 'policy_intelligence') {
        policyConfig = pluginConfig;
      }
    }
    final futures = <Future<void>>[];
    for (final pluginConfig in config.plugins.where(
      (plugin) => plugin.id != 'policy_intelligence',
    )) {
      if (_token.isCancelled) break;
      final client = clients[pluginConfig.id];
      if (client == null) {
        final message =
            'Plugin ${pluginConfig.id} is configured but unavailable.';
        diagnostics.add(message);
        controller.add(PluginRunFailed(pluginConfig.id, message));
        continue;
      }
      definitions.addAll(client.manifest.checks);
      controller.add(PluginRunStarted(pluginConfig.id));
      if (client.manifest.requiresNetwork &&
          (request.offline || !config.networkAllowed)) {
        final skipped = client.manifest.checks
            .map(
              (check) => CheckResult(
                checkId: check.id,
                status: CheckStatus.skipped,
                summary: request.offline
                    ? 'Skipped because offline mode is enabled.'
                    : 'Skipped because project policy disallows network access.',
              ),
            )
            .toList();
        results.addAll(skipped);
        controller.add(PluginRunCompleted(pluginConfig.id, skipped));
        continue;
      }
      futures.add(
        _runPlugin(
          request,
          pluginConfig,
          client,
          results,
          diagnostics,
          controller,
        ),
      );
    }
    await Future.wait(futures);
    if (policyConfig != null && !_token.isCancelled) {
      final client = clients[policyConfig.id];
      if (client == null) {
        final message =
            'Plugin ${policyConfig.id} is configured but unavailable.';
        diagnostics.add(message);
        controller.add(PluginRunFailed(policyConfig.id, message));
      } else {
        definitions.addAll(client.manifest.checks);
        controller.add(PluginRunStarted(policyConfig.id));
        final snapshot = buildPolicyAppSnapshot(
          results: List<CheckResult>.unmodifiable(results),
          secretValues: secretValues,
        );
        await _runPlugin(
          request,
          policyConfig,
          client,
          results,
          diagnostics,
          controller,
          additionalConfiguration: {'appSnapshot': snapshot.toJson()},
        );
      }
    }
    if (_token.isCancelled) {
      controller.add(const DoctorRunCancelled());
    } else {
      controller.add(
        DoctorRunCompleted(
          calculateReport(
            definitions: definitions,
            results: results,
            threshold: config.threshold,
            weightOverrides: config.weightOverrides,
            diagnostics: diagnostics,
          ),
        ),
      );
    }
    await controller.close();
  }

  Future<void> _runPlugin(
    DoctorRunRequest request,
    PluginConfig pluginConfig,
    PluginClient client,
    List<CheckResult> results,
    List<String> diagnostics,
    StreamController<DoctorRunEvent> controller, {
    Map<String, Object?> additionalConfiguration = const {},
  }) async {
    try {
      final pluginResults = await client.check(
        CheckRequest(
          protocolVersion: protocolVersion,
          projectRoot: request.projectRoot,
          platforms: config.platforms,
          offline: request.offline,
          configuration: {
            ...pluginConfig.configuration,
            'attestations': config.attestations,
            'acceptedPolicies': config.acceptedPolicies,
            ...additionalConfiguration,
          },
        ),
      );
      if (_token.isCancelled) return;
      results.addAll(pluginResults);
      controller.add(PluginRunCompleted(pluginConfig.id, pluginResults));
    } on Object catch (error) {
      if (_token.isCancelled) return;
      final diagnostic = redactSecrets(
        'Plugin ${pluginConfig.id} failed: $error',
        secretValues,
      );
      diagnostics.add(diagnostic);
      controller.add(PluginRunFailed(pluginConfig.id, diagnostic));
    }
  }

  @override
  Future<void> cancel() async {
    _token.cancel();
    await Future.wait([
      for (final client in clients.values)
        if (client is CancellablePluginClient) client.cancel(),
    ]);
  }
}
