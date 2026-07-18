# Ready-to-Ship Flutter App

`ready-to-ship-flutter-app` is an open-source, deterministic production-readiness doctor for Android Flutter applications. It inspects Android release configuration, executes quality and release checks, and produces a CI-safe verdict.

It is a CLI rather than an agent skill: the same repository and lock file produce the same score without requiring an AI agent. An agent skill can call the JSON interface later to explain or remediate findings.

## Install and run

The project currently requires Dart 3.11 or newer and targets Flutter 3.44 for its release-check fixtures.

```bash
dart pub global activate ready_to_ship_flutter_app
cd path/to/flutter_app
ready-to-ship-flutter-app init
ready-to-ship-flutter-app doctor
```

Commit `.ready_to_ship.yaml` and `ready_to_ship.lock`. The default verdict requires at least 90% and no critical failure.

In an interactive terminal, `doctor` opens a yellow keyboard dashboard. It streams plugin progress and lets you inspect evidence without modifying the project:

```text
✦ Ready to Ship
NOT READY · Score 82% · Target 90%
critical blocker · F1 W0 M0 P0 S0
FINDINGS 1/1 · all
❯ ● android.signing
    Debug signing blocks release.
    Evidence: Debug certificate.
    Fix: Use upload key.
───────────────────────────────────
jk · enter · ? · q
```

The frame and optional counts compress as the viewport shrinks; even the minimum layout retains the run phase or verdict, selected finding header and summary, and compact help/quit affordances. Supported terminals use yellow branding plus semantic status colors. `NO_COLOR` or `--color never` removes ANSI color while preserving glyph and text labels.

Use Arrow keys or `j`/`k` to move, Enter or Space to expand, `f` to cycle filters, `/` to search, `y` to copy, `r` to rerun, `?` for help, and `q` or Escape to quit. Ctrl-C or confirmed cancellation exits `130` and restores the terminal.

The output adapts automatically:

- TTY input and output: interactive TUI
- pipes, redirects, `TERM=dumb`, or `--no-tui`: stable plain text
- `--format json`: schema-versioned JSON without progress or ANSI
- `NO_COLOR` or `--color never`: accessible no-color output
- `--tui`: require an interactive-capable terminal

```text
READY — 94.2% (threshold 90.0%)
  flutter: 100.0%
  android: 91.7%
```

For CI or agent integrations:

```bash
ready-to-ship-flutter-app doctor --format json
ready-to-ship-flutter-app doctor --offline
```

Exit codes are stable:

- `0`: ready to ship
- `1`: trustworthy report, but not ready
- `2`: configuration, lock, plugin, or execution error prevented a trustworthy verdict

## Check packs

`init` enables two bundled plugins:

- Flutter project, version, dependency, analysis, test, build, and tracked-secret checks
- Android application ID, signing, target API, manifest security, permissions, and exported components

Two bundled plugins are opt-in:

- `policy_intelligence` retrieves allowlisted official store-policy pages and uses the OpenAI Responses API to create cited advisory proposals.
- `playbook` enables Firebase, RevenueCat/AdMob, CI/CD, Clean Architecture, performance, and launch profiles.

Add either entry to `.ready_to_ship.yaml` and `ready_to_ship.lock`, or publish/install it independently through the plugin lifecycle. AI proposals never affect the score until explicitly reviewed and accepted:

```bash
export OPENAI_API_KEY=...
ready-to-ship-flutter-app doctor
ready-to-ship-flutter-app policy accept <proposal-id>
```

The key is read only from the environment and is never written to configuration, lock files, caches, evidence, or logs.

## Documentation

- [Configuration and scoring](docs/configuration.md)
- [Plugin authoring and protocol](docs/plugin-authoring.md)
- [Security and trust model](docs/security.md)
- [CI integration](docs/ci.md)
- [JSON schemas](docs/schemas)
- [Architecture and contribution boundaries](docs/architecture.md)
- [Contributing](CONTRIBUTING.md)

The CLI diagnoses Android release readiness. It does not submit applications, replace Play Store tooling, or predict product-market fit.

## License

GPL-3.0. See [LICENSE](LICENSE).
