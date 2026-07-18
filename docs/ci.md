# CI integration

Commit `.ready_to_ship.yaml` and `ready_to_ship.lock`, install the pinned CLI version, and retain the exit code:

```yaml
- run: dart pub global activate ready_to_ship_flutter_app 0.1.0
- run: ready-to-ship-flutter-app doctor --format json > ready-to-ship-report.json
- uses: actions/upload-artifact@v4
  if: always()
  with:
    name: ready-to-ship-report
    path: ready-to-ship-report.json
```

Run Android checks on Linux, macOS, or Windows. Run iOS archive feasibility on macOS; other hosts report that check as skipped. Keep signing credentials in the CI secret store and never echo them. `--offline` is suitable for pull requests that must not access external policy sources.

