import 'package:ready_to_ship_flutter_app/src/composition/bundled_plugins.dart';
import 'package:test/test.dart';

void main() {
  test('compiled executable launched through PATH invokes itself directly', () {
    expect(
      resolveBundledPluginCommand(
        const ['@bundled:flutter_core'],
        executable: '/usr/local/bin/ready-to-ship-flutter-app',
        script: '/working/directory/ready-to-ship-flutter-app',
      ),
      ['/usr/local/bin/ready-to-ship-flutter-app', '_plugin', 'flutter_core'],
    );
  });

  test('source execution retains the Dart script argument', () {
    expect(
      resolveBundledPluginCommand(
        const ['@bundled:flutter_core'],
        executable: '/sdk/bin/dart',
        script: '/repo/bin/ready_to_ship_flutter_app.dart',
      ),
      [
        '/sdk/bin/dart',
        '/repo/bin/ready_to_ship_flutter_app.dart',
        '_plugin',
        'flutter_core',
      ],
    );
  });
}
