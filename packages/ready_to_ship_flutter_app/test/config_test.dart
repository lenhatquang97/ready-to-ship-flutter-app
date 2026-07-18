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
}
