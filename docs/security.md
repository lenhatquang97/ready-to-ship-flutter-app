# Security and trust model

Plugins execute with the developer's operating-system permissions. Install only trusted packages, review publisher ownership and source, pin versions in `ready_to_ship.lock`, and review lock changes in pull requests.

The core provides process isolation, protocol/version validation, a five-minute timeout, a one-megabyte output limit, diagnostics separate from app failures, and redaction of known secret values and common secret assignments. This is not an OS sandbox.

Configuration receives only safe values. Plugins that need a secret read it from their own environment. `.ready_to_ship.yaml`, `ready_to_ship.lock`, reports, evidence, and policy caches must never contain credentials or private signing material.

Network plugins declare `requiresNetwork`. They run only when project policy allows network access and `--offline` is absent. The Android-only policy-intelligence plugin accepts HTTPS sources only from the official Google Play and Android hosts `support.google.com` and `developer.android.com`; Apple sources are neither fetched by default nor allowlisted. Retrieved pages are treated as untrusted data, limited before analysis, and cached with URL, timestamp, and SHA-256 hash.

OpenAI extraction uses `store: false` and produces advisory proposals. AI text cannot create executable code or immediately change a readiness verdict. A developer must review the cited official source and run `policy accept` before the normalized rule enters versioned project policy.
