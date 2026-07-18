# Configuration and scoring

`.ready_to_ship.yaml` is project policy. `init` writes JSON because JSON is valid YAML and preserves unambiguous machine edits.

```yaml
threshold: 90
platforms: [android, ios]
networkAllowed: false
weights:
  flutter.analyze: 10
plugins:
  - id: flutter_core
    command: ["@bundled:flutter_core"]
    configuration:
      runCommands: true
      runBuilds: true
  - id: playbook
    command: ["@bundled:playbook"]
    configuration:
      profiles: [firebase, monetization, ci]
attestations:
  manual.privacy_policy:
    status: complete
    evidence: https://example.com/privacy
    reviewedAt: 2026-07-18
    appVersion: 1.0.0+1
acceptedPolicies: []
```

`networkAllowed` must be true before a network plugin runs. `--offline` overrides it. Disabled command/build checks remain visible as skipped.

Each applicable check has a positive default weight. Pass earns the full weight, warning earns half, and fail or pending manual evidence earns zero. A legitimate skip is removed from the denominator. A critical failure forces `NOT READY` even if the score reaches the threshold. Plugin or configuration diagnostics make the report untrustworthy and produce exit code 2.

Attestations require `status`, a non-empty evidence note or URL, `reviewedAt`, and the current `pubspec.yaml` version. Evidence older than 180 days or belonging to another app release is pending again.

`ready_to_ship.lock` pins every configured plugin's ID, version, and protocol. Doctor refuses missing or mismatched entries. Commit both files so local and CI runs resolve the same policy.

