# Ready-to-Ship Flutter App

`ready-to-ship-flutter-app` is an open-source, deterministic production-readiness doctor for Flutter applications. It inspects Android and iOS release configuration, executes quality and release checks, merges versioned human evidence, and produces a CI-safe verdict.

It is a CLI rather than an agent skill: the same repository and lock file produce the same score without requiring an AI agent. An agent skill can call the JSON interface later to explain or remediate findings.

## What problem does it solve?

Release readiness is usually spread across platform configuration, quality gates, and human evidence. The CLI turns those inputs into one repeatable decision:

```mermaid
flowchart LR
  ANDROID["Android release config"] --> CLI["Ready-to-Ship doctor"]
  IOS["iOS release config"] --> CLI
  QUALITY["Analysis, tests, and builds"] --> CLI
  EVIDENCE["Store and policy evidence"] --> CLI
  CLI --> VERDICT["Deterministic readiness verdict"]
  VERDICT --> LOCAL["Actionable local report"]
  VERDICT --> CI["Stable CI exit code"]
```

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
◇ READY TO SHIP
82.0% · NOT READY

Findings 12/12 · blockers
❯ android.signing  [FAIL] Release uses debug signing.
    Fix: Configure a protected upload key.

↑↓/jk move · enter expand · f filter · / search · y copy · r rerun · ? help · q quit
```

Use Arrow keys or `j`/`k` to move, Enter or Space to expand, `f` to cycle filters, `/` to search, `y` to copy, `r` to rerun, `?` for help, and `q` to quit. Ctrl-C or confirmed cancellation exits `130` and restores the terminal.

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
  ios: 93.3%
  store: 87.5%
```

For CI or agent integrations:

```bash
ready-to-ship-flutter-app doctor --format json
ready-to-ship-flutter-app doctor --offline
```

## How it works

```mermaid
flowchart LR
  INPUTS[".ready_to_ship.yaml + ready_to_ship.lock"] --> LOAD["Load compatible plugins"]
  LOAD --> PLUGINS["Run versioned plugin checks concurrently"]
  PLUGINS --> RESULTS["Collect and redact results"]
  RESULTS --> SCORE["Calculate score and verdict"]
  SCORE --> REPORT["One doctor report"]
  REPORT --> TUI["Interactive TUI"]
  REPORT --> TEXT["Plain text"]
  REPORT --> JSON["Versioned JSON"]
  REPORT --> EXIT["Exit code 0, 1, or 2"]
```

Scoring is independent of presentation: interactive terminals, redirected output, and automation receive the same underlying verdict.

Exit codes are stable:

- `0`: ready to ship
- `1`: trustworthy report, but not ready
- `2`: configuration, lock, plugin, or execution error prevented a trustworthy verdict

## Check packs

`init` enables four bundled plugins:

- Flutter project, version, dependency, analysis, test, build, and tracked-secret checks
- Android application ID, signing, target API, manifest security, permissions, and exported components
- iOS bundle ID, signing, App Transport Security, privacy descriptions, and entitlements
- Versioned store, testing, privacy, terms, and support attestations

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

### Architecture at a glance

```mermaid
flowchart TB
  CLI["CLI commands and composition"] --> APP["Application orchestration"]
  PRESENTATION["TUI, plain text, and JSON presentation"] --> APP
  APP --> CORE["Framework-free core: events, scoring, session state"]
  APP --> SDK["Versioned plugin SDK and protocol"]
  PLUGINS["Official and third-party subprocess plugins"] --> SDK
```

Dependencies point toward the framework-free core and versioned contracts. Presentation cannot change scoring or verdicts.

- [Configuration and scoring](docs/configuration.md)
- [Plugin authoring and protocol](docs/plugin-authoring.md)
- [Security and trust model](docs/security.md)
- [CI integration](docs/ci.md)
- [JSON schemas](docs/schemas)
- [Architecture and contribution boundaries](docs/architecture.md)
- [Contributing](CONTRIBUTING.md)

The CLI diagnoses release readiness. It does not submit applications, replace fastlane/store tooling, or predict product-market fit.

## License

GPL-3.0. See [LICENSE](LICENSE).
