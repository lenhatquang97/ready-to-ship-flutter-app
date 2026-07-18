# ready_to_ship_flutter_app

The executable package for the Ready-to-Ship Flutter App doctor. Interactive terminals receive a yellow, keyboard-navigable findings dashboard; pipes receive stable text and `--format json` remains CI-safe.

```bash
dart pub global activate ready_to_ship_flutter_app
cd path/to/flutter_app
ready-to-ship-flutter-app init
ready-to-ship-flutter-app doctor
```

Keys: `↑↓`/`jk` move, Enter/Space expands, `f` filters, `/` searches, `y` copies, `r` reruns, `?` opens help, and `q` quits. Use `--no-tui`, `--color never`, or `--format json` for deterministic fallbacks.

See the [repository README](https://github.com/lenhatquang97/ready-to-ship-flutter-app) for configuration, architecture, plugin authoring, security, and CI usage.
