import 'dart:io';

import 'package:test/test.dart';

void main() {
  test('core has no infrastructure or presentation imports', () {
    final forbidden = RegExp(
      r'''import ['"](?:dart:io|package:(?:args|dart_tui|http)/)''',
    );
    final violations = <String>[];
    for (final file in Directory(
      'packages/ready_to_ship_core/lib',
    ).listSync(recursive: true).whereType<File>()) {
      if (forbidden.hasMatch(file.readAsStringSync())) {
        violations.add(file.path);
      }
    }
    expect(violations, isEmpty);
  });
}
