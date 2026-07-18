# Plugin authoring

Plugins are Dart packages that use `ready_to_ship_plugin_sdk` and expose an executable. The CLI installs external plugins through `dart pub global activate`, asks the executable for its manifest, verifies its identity, and locks the returned version and protocol.

```dart
import 'package:ready_to_ship_plugin_sdk/ready_to_ship_plugin_sdk.dart';

final class ExamplePlugin implements ReadyToShipPlugin {
  @override
  PluginManifest get manifest => const PluginManifest(
    id: 'example',
    name: 'Example checks',
    version: '1.0.0',
    protocolVersion: protocolVersion,
    supportedPlatforms: {'android', 'ios'},
    requiresNetwork: false,
    checks: [
      CheckDefinition(
        id: 'example.release',
        title: 'Example release setting',
        category: 'example',
        defaultWeight: 5,
      ),
    ],
  );

  @override
  Future<List<CheckResult>> check(CheckRequest request) async => const [
    CheckResult(
      checkId: 'example.release',
      status: CheckStatus.pass,
      summary: 'The setting is present.',
    ),
  ];
}

Future<void> main(List<String> arguments) =>
    runPlugin(ExamplePlugin(), arguments: arguments);
```

Declare an executable with the same name developers pass to `plugin add`:

```yaml
executables:
  ready_to_ship_example: ready_to_ship_example
```

```bash
ready-to-ship-flutter-app plugin add ready_to_ship_example 1.0.0
ready-to-ship-flutter-app plugin list
ready-to-ship-flutter-app plugin update ready_to_ship_example
ready-to-ship-flutter-app plugin remove example
```

The executable prints its `PluginManifest` for `--manifest`. For checks, it reads one `CheckRequest` JSON line from stdin and writes one protocol response line to stdout. Keep logs on stderr, return every declared check exactly once, and never return secrets as evidence. The core owns weights, scores, critical caps, report formatting, and exit codes.

Protocol `1.x` additions must remain backward compatible. Breaking fields or semantics require protocol `2.0.0`. See the machine-readable schemas in `docs/schemas`.

