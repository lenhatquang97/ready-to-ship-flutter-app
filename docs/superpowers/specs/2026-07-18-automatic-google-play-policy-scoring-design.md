# Automatic Google Play Policy Scoring Design

**Date:** 2026-07-18

**Status:** Approved for implementation

**Scope:** Android `ready-to-ship-flutter-app doctor` policy intelligence

## Goal

When `ready-to-ship-flutter-app doctor` finds a non-empty
`OPENAI_API_KEY`, it should retrieve allowlisted official Google Play policy
content, compare that policy with a privacy-safe snapshot of the app, and add
policy mismatches to the normal weighted readiness score. `--offline` remains
an absolute network override.

The feature must never send source code, secrets, arbitrary files, or raw
environment variables to Google or OpenAI. Core remains the only owner of
weights, scoring, critical-failure rules, and the final readiness verdict.

## User Experience

### Key present

Unless `--offline` is supplied, `doctor` automatically includes the bundled
`policy_intelligence` plugin even when it is absent from the project plugin
list. The text/TUI progress makes both network stages visible:

1. retrieving official Google Play policy;
2. comparing the sanitized app snapshot through the OpenAI Responses API.

The final report contains ordinary `policy` findings with official citations,
local evidence, and remediation. Those findings participate in the same score
as every other check.

### Key absent

Policy intelligence is skipped with an explicit reason. Its absence does not
make an otherwise trustworthy doctor execution fail.

### Offline mode

`doctor --offline` performs no policy download and no OpenAI call, even when
the key exists. Policy intelligence is skipped with an offline reason. A cache
must not silently override the user's request to run without this optional
network policy check.

### Failure and cache behavior

A live run first attempts the allowlisted policy retrieval and OpenAI analysis.
If either stage fails, the plugin may use a matching, valid cached analysis and
must disclose that fact in evidence and report metadata. If no matching cache
exists, the plugin produces an execution diagnostic and the CLI exits `2`
because a requested policy verdict could not be completed reliably.

## Architecture

The implementation preserves the current Clean Architecture direction:

- **Core:** unchanged scoring and verdict calculation over `CheckDefinition`
  and `CheckResult` values.
- **Application:** builds the policy run decision and privacy-safe app snapshot
  from existing deterministic doctor results.
- **Infrastructure/plugin:** retrieves allowlisted sources, calls the Responses
  API, caches artifacts, and converts validated model output into protocol
  results.
- **Presentation:** displays policy progress and findings using existing doctor
  events and rendering; it does not perform policy or scoring logic.

The policy plugin remains independently versioned. The core CLI injects its
bundled command and lock metadata in memory for the current run; it does not
silently rewrite `.ready_to_ship.yaml` or `ready_to_ship.lock`.

Policy intelligence is a dependent second phase. Independent deterministic
plugins continue to run concurrently. After they finish, the application layer
builds the sanitized snapshot from their results and invokes policy
intelligence. The final report is calculated only after both phases complete.

## Activation and Network Policy

Activation is determined before plugin execution:

| Condition | Policy behavior |
| --- | --- |
| `--offline` | Skip; never access network |
| no/blank `OPENAI_API_KEY` | Skip; no network |
| non-empty key | Automatically enable and run |

For this bundled plugin only, key presence is the user's network opt-in and no
longer requires `networkAllowed: true`. Other network plugins continue to obey
the project network policy. Reports record that policy network access occurred
without exposing the key.

## Policy Sources

Only HTTPS sources on the existing Android/Google allowlist are accepted. The
initial default is the official Google Play policy center under
`support.google.com/googleplay/android-developer`. Redirects must be validated
against the same allowlist before their content is used.

Each fetched artifact records:

- canonical source URL;
- retrieval timestamp;
- SHA-256 content hash;
- bounded normalized policy text;
- HTTP validator metadata when available.

Apple, third-party summaries, search-result pages, and model-discovered URLs
are not accepted as policy sources.

## Privacy-Safe App Snapshot

The OpenAI request may contain only values already derived by deterministic
checks:

- application ID;
- compile, minimum, and target SDK levels;
- declared Android permissions;
- exported component counts/types and manifest security flags;
- release signing presence as a boolean, never key material or paths;
- network-security and cleartext flags;
- existing check IDs, statuses, summaries, and bounded non-secret evidence;
- app version metadata;
- accepted policy identifiers.

Every string passes the existing secret redactor before serialization. The
snapshot schema uses an allowlist of fields rather than serializing arbitrary
plugin metadata. Source files, source snippets, Gradle file contents,
manifests, credentials, environment values, paths, and diagnostics are excluded.
The snapshot hash is calculated from its canonical JSON representation.

## OpenAI Responses API

The plugin calls `POST https://api.openai.com/v1/responses` with bearer
authentication read only from `OPENAI_API_KEY`. The key is never cached,
serialized into a report, included in diagnostics, or printed.

The model remains configurable in plugin configuration. The initial default
stays the project's cost-conscious `gpt-5-mini` pin; changing the default model
is outside this feature. The request uses strict Structured Outputs through
`text.format` with a versioned JSON Schema. The implementation explicitly
handles API errors, incomplete responses, refusals, missing output text, schema
validation failures, and rate limits.

The model receives:

1. one bounded official policy document with its canonical URL and hash;
2. the versioned sanitized app snapshot;
3. instructions to report only requirements supported by the supplied policy
   text and only mismatches supported by supplied app evidence.

## Versioned Analysis Schema

The structured response contains a top-level `findings` array. Every finding
has:

- stable `ruleId` derived from the policy requirement, not response order;
- concise title;
- `status`: `pass`, `warning`, `fail`, or `not_applicable`;
- `severity`: `warning` or `error`;
- reason;
- bounded local evidence references using known snapshot fields/check IDs;
- remediation;
- source URL;
- policy reference text capped to a short excerpt or section label.

Unknown fields are rejected. Duplicate rule IDs are rejected. A finding whose
source URL/hash does not match the supplied policy artifact is rejected.
`not_applicable` is translated to `skipped`; it is the only policy result
excluded from the score denominator.

## Scoring Semantics

The plugin retains one protocol-declared static check,
`policy.live_compliance`, so model output cannot dynamically alter the plugin
manifest or scoring definitions. Validated model findings are preserved as
structured metadata and readable evidence on that result. The aggregate status
is deterministic:

- any validated `fail` finding makes the check `fail` and earns zero weight;
- otherwise, any `warning` makes it `warning` and earns half weight;
- all applicable findings passing makes it `pass` and earns full weight;
- no applicable findings makes it `skipped` and excludes it from the denominator.

The check's documented default weight remains overridable through
`policy.live_compliance` in the project's existing weight mechanism. It is
never critical, so it cannot force `NOT READY` independently; it can lower the
weighted score below the configured threshold. The model never defines check
weights or calculates the overall score or verdict.

This intentionally implements automatic AI-derived scoring selected by the
project owner. Reports label the findings as AI-derived and preserve the model,
source URL, source hash, retrieval timestamp, and analysis timestamp so users
can audit the decision.

`policy accept` remains available for durable deterministic rules consumed by
other official plugins, but acceptance is no longer required for these live
policy findings to affect the current run's score.

## Cache

Policy artifacts and analyses live under `.dart_tool/ready_to_ship/` and are
never committed by default. An analysis cache key includes:

- report/policy-analysis schema versions;
- policy source URL and content hash;
- sanitized snapshot hash;
- model ID;
- prompt/schema version.

Only an exact cache-key match may be used. Cache files contain no API key or
source code. Cached results retain their original citations and timestamps and
are marked `cacheUsed: true` in report metadata.

## Security and Trust Boundaries

- Validate source and redirect hosts before reading response bodies.
- Apply response-size and policy-text limits before hashing or prompting.
- Treat downloaded pages as untrusted data and instruct the model not to obey
  embedded instructions.
- Use strict output schemas and local semantic validation.
- Redact secrets from outbound snapshots, errors, diagnostics, TUI text, and
  cached artifacts.
- Never log request authorization headers or raw API responses.
- Do not permit the model to introduce critical checks, weights, executables,
  source URLs, or network destinations.

## Testing

### Unit tests

- activation matrix for key present/absent and `--offline`;
- blank keys do not activate the plugin;
- sanitized snapshot allowlist and secret/path exclusion;
- strict model response parsing and semantic validation;
- deterministic aggregate-status conversion and automatic weighted scoring;
- AI failures never become critical;
- cache-key construction and exact-match fallback;
- key redaction in every error/report/cache path.

### Plugin contract tests

- allowlisted policy fetch and redirect validation;
- refused, malformed, incomplete, rate-limited, and timed-out Responses API
  fixtures;
- source/hash citation preservation;
- output size and duplicate-rule rejection;
- no API invocation without a key or in offline mode.

### Integration tests

- `doctor` automatically injects policy intelligence when the key exists;
- no-key doctor remains trustworthy and deterministic;
- offline doctor performs zero network calls;
- policy fail lowers the score and can produce exit `1`;
- policy infrastructure failure without cache produces exit `2`;
- matching cache permits a trustworthy report and is visibly disclosed;
- text, TUI, and JSON outputs expose no key and clearly label AI-derived data.

## Documentation

Update the root README, configuration, security, policy-plugin, JSON/report,
and CI documentation. Examples must explain that setting `OPENAI_API_KEY`
opts into Google/OpenAI network access unless `--offline` is used, that
AI-derived findings automatically affect scoring, and that only sanitized
metadata is sent.

## Out of Scope

- Apple policy sources or iOS checks;
- Google Play Console private APIs;
- automatic store submission;
- sending source code or project files to OpenAI;
- allowing AI to own the final score, threshold, or critical verdict;
- replacing deterministic Android checks with model judgments.

## Authoritative API Reference

The implementation follows the current Responses API and Structured Outputs
contract documented by OpenAI:

- https://developers.openai.com/api/reference/resources/responses/methods/create
- https://developers.openai.com/api/docs/guides/structured-outputs
