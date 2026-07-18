# Contributing

Thanks for helping Flutter developers ship with more confidence. Small, focused changes with tests are easiest to review.

## Local setup

Use Dart 3.11 and Flutter 3.44, then run:

```bash
dart pub get
dart format --output=none --set-exit-if-changed .
dart analyze
dart test packages/ready_to_ship_core/test packages/ready_to_ship_plugin_sdk/test packages/ready_to_ship_flutter_app/test plugins/*/test
```

Run the CLI from source against a Flutter application:

```bash
dart run /path/to/repo/packages/ready_to_ship_flutter_app/bin/ready_to_ship_flutter_app.dart init
dart run /path/to/repo/packages/ready_to_ship_flutter_app/bin/ready_to_ship_flutter_app.dart doctor
```

Test the installed-command path with:

```bash
dart pub global activate --source path packages/ready_to_ship_flutter_app
ready-to-ship-flutter-app doctor
```

## Change workflow

1. Open or reference an issue for behavior changes.
2. Add a failing unit, contract, golden, or integration test first.
3. Keep domain and application code independent from terminal, process, filesystem, HTTP, and framework adapters.
4. Preserve report schema, protocol, score, and exit-code compatibility unless the change explicitly versions that interface.
5. Run formatting, analysis, and the complete test suite before opening a pull request.

Do not commit API keys, signing files, store credentials, or real user evidence. Plugin code executes with the developer's permissions; additions must document commands, network access, and trust implications.

See [the architecture guide](docs/architecture.md) and [the dart_tui ADR](docs/adr/0001-use-dart-tui.md).
