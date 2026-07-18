# ready_to_ship_flutter_app

The executable package for the Ready-to-Ship Flutter App doctor. Interactive terminals receive a yellow, keyboard-navigable findings dashboard; pipes receive stable text and `--format json` remains CI-safe.

```bash
dart pub global activate ready_to_ship_flutter_app
cd path/to/flutter_app
ready-to-ship-flutter-app init
ready-to-ship-flutter-app doctor
```

## Doctor output modes

```bash
ready-to-ship-flutter-app doctor
ready-to-ship-flutter-app doctor --no-tui
ready-to-ship-flutter-app doctor --format json
ready-to-ship-flutter-app doctor --color never
```

`doctor` automatically opens the TUI when both input and output are capable terminals. `--no-tui` selects deterministic text, `--format json` always bypasses the TUI for machine-readable output, and `--color never` disables ANSI color. Piped output also selects deterministic text and respects `NO_COLOR`.

## Framed doctor experience

Where terminal space permits, the TUI immediately displays the yellow framed `✦ Ready to Ship · Flutter Doctor` title. The constrained layout uses an unframed single-line title to preserve room for readiness information and findings. While checks run, a progressive plugin meter shows completed and total plugins, the active plugin, and findings as they arrive. The final `READY` or `NOT READY` verdict and score are authoritative only after the complete report arrives; no provisional score is shown while checks are running.

The layout responds to the available width and height with wide, standard, compact, and constrained modes. Findings reflow within the viewport, and expanded evidence, impact, remediation, and duration text wraps instead of being cut off.

Status glyphs identify each finding:

- `●` failed
- `▲` warning
- `◆` manual review
- `✓` passed
- `–` skipped

The selected finding is marked with `❯`. Use `--color never` or `NO_COLOR` for color-free output; status glyphs and labels remain visible without color.

## Keyboard controls

- `↑`/`↓` or `k`/`j`: move between findings
- `→`/`←`: expand or collapse a finding
- Enter or Space: toggle expanded details
- `f`: cycle status filters
- `/`: search findings; Enter applies and Escape cancels
- `y`: copy the selected finding
- `r`: rerun the doctor
- `?`: toggle help
- `q` or Escape: quit; while a run is active, confirm cancellation when prompted

See the [repository README](https://github.com/lenhatquang97/ready-to-ship-flutter-app) for configuration, architecture, plugin authoring, security, and CI usage.
