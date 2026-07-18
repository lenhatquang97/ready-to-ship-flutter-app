import 'package:ready_to_ship_flutter_app/ready_to_ship_flutter_app.dart';
import 'package:test/test.dart';

void main() {
  test('uses production-ready defaults for a minimal config', () {
    final config = ProjectConfig.fromYaml('''
plugins: []
''');

    expect(config.threshold, 90);
    expect(config.platforms, {'android'});
    expect(config.networkAllowed, isFalse);
  });

  test('rejects unsupported platforms', () {
    expect(
      () => ProjectConfig.fromYaml('platforms: [web]\nplugins: []'),
      throwsA(isA<FormatException>()),
    );
  });

  test('parses weight overrides and plugin configuration', () {
    final config = ProjectConfig.fromYaml('''
threshold: 95
networkAllowed: true
weights:
  flutter.analyze: 8
plugins:
  - id: flutter_core
    command: [dart, run, ready_to_ship_flutter_core]
    configuration:
      runTests: false
''');

    expect(config.threshold, 95);
    expect(config.weightOverrides['flutter.analyze'], 8);
    expect(config.plugins.single.id, 'flutter_core');
    expect(config.plugins.single.configuration['runTests'], isFalse);
  });

  test('rejects thresholds outside 0 through 100', () {
    expect(
      () => ProjectConfig.fromYaml('threshold: 101\nplugins: []'),
      throwsA(isA<FormatException>()),
    );
  });

  test('activates bundled policy intelligence without mutating config', () {
    final original = ProjectConfig(plugins: const []);

    final execution = original.withBundledPolicyIntelligence();

    expect(execution.plugins.map((plugin) => plugin.id), [
      'policy_intelligence',
    ]);
    expect(execution.plugins.single.command, ['@bundled:policy_intelligence']);
    expect(original.plugins, isEmpty);
    expect(original.toJson()['plugins'], isEmpty);
  });

  test(
    'copyWith preserves all policy fields and avoids duplicate activation',
    () {
      const configuredPolicy = PluginConfig(
        id: 'policy_intelligence',
        command: ['custom-policy'],
        configuration: {'model': 'custom-model'},
      );
      final original = ProjectConfig(
        threshold: 94,
        platforms: const {'android'},
        networkAllowed: true,
        weightOverrides: const {'android.target_api': 8},
        plugins: const [configuredPolicy],
        attestations: const {
          'release': {'approved': true},
        },
        acceptedPolicies: const [
          {'id': 'accepted-policy'},
        ],
      );

      final copied = original.copyWith(plugins: const [configuredPolicy]);
      final execution = original.withBundledPolicyIntelligence();

      expect(copied.threshold, original.threshold);
      expect(copied.platforms, original.platforms);
      expect(copied.networkAllowed, original.networkAllowed);
      expect(copied.weightOverrides, original.weightOverrides);
      expect(copied.attestations, original.attestations);
      expect(copied.acceptedPolicies, original.acceptedPolicies);
      expect(execution, same(original));
      expect(execution.plugins, [same(configuredPolicy)]);
    },
  );
}
