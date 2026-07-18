# Automatic Google Play Policy Scoring Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Make `ready-to-ship-flutter-app doctor` automatically retrieve and score Google Play policy mismatches when `OPENAI_API_KEY` is present, without sending source code or secrets.

**Architecture:** Existing deterministic plugins run concurrently, then a bundled `policy_intelligence` plugin runs as a dependent second phase with a versioned, allowlisted app snapshot. The plugin fetches only allowlisted official sources, calls the OpenAI Responses API with strict Structured Outputs, caches exact-key analyses, and returns one non-critical `policy.live_compliance` result whose status is aggregated deterministically. Core continues to calculate the weighted score and final verdict.

**Tech Stack:** Dart 3.11, `http`, `crypto`, OpenAI Responses API, strict JSON Schema Structured Outputs, existing JSON-over-stdio plugin protocol, `package:test`.

## Global Constraints

- Android only; never add Apple or iOS sources/checks.
- `--offline` performs zero policy or OpenAI network access.
- A non-empty `OPENAI_API_KEY` opts the bundled policy plugin into network access even when `networkAllowed` is false.
- No source code, arbitrary files, raw environment variables, credentials, paths, or diagnostics may be sent to OpenAI.
- Never persist or print `OPENAI_API_KEY`; pass it only as a bearer credential and include it in CLI redaction values.
- Only HTTPS sources on the explicit Google/Android allowlist are accepted, including after redirects.
- Use the existing configurable model with the existing `gpt-5-mini` default.
- AI output may lower the weighted score but may never create a critical check, define weights, or calculate the verdict.
- Preserve the existing plugin protocol major version and JSON report schema unless a wire change is unavoidable; this plan requires no wire change.
- Maintain the Clean Architecture rule that only `presentation/tui/dart_tui_app.dart` imports `package:dart_tui`.
- Follow TDD for every behavior change and commit each task independently on `main`; do not push until final verification and review pass.

---

## File Structure

### Application package

- Create `packages/ready_to_ship_flutter_app/lib/src/application/policy_app_snapshot.dart`: pure allowlisted snapshot model, canonical JSON, SHA-256 hash, and builder from deterministic results.
- Modify `packages/ready_to_ship_flutter_app/lib/src/application/streaming_doctor_run.dart`: split independent and dependent execution phases and pass the snapshot to policy intelligence.
- Modify `packages/ready_to_ship_flutter_app/lib/src/commands/doctor_command.dart`: always resolve the bundled policy plugin in memory and keep lock/config files unchanged.
- Modify `packages/ready_to_ship_flutter_app/lib/src/config.dart`: add an immutable helper for an in-memory bundled plugin without exposing mutation.

### Deterministic evidence producers

- Modify `plugins/ready_to_ship_android_release/lib/ready_to_ship_android_release.dart`: add privacy-safe structured metadata to existing results.
- Modify `plugins/ready_to_ship_flutter_core/lib/ready_to_ship_flutter_core.dart`: add app version metadata only.

### Policy plugin

- Create `plugins/ready_to_ship_policy_intelligence/lib/src/policy_models.dart`: source artifact, snapshot input, finding, analysis, and cache-key models with strict parsing.
- Create `plugins/ready_to_ship_policy_intelligence/lib/src/policy_source_client.dart`: allowlist, redirect validation, size limit, normalization, and hashing.
- Create `plugins/ready_to_ship_policy_intelligence/lib/src/openai_policy_analyzer.dart`: Responses API request/response handling and strict schema.
- Create `plugins/ready_to_ship_policy_intelligence/lib/src/policy_cache.dart`: exact-key cache read/write and stale/mismatch rejection.
- Create `plugins/ready_to_ship_policy_intelligence/lib/src/policy_intelligence_plugin.dart`: orchestration, cache fallback, and aggregate result.
- Modify `plugins/ready_to_ship_policy_intelligence/lib/ready_to_ship_policy_intelligence.dart`: export the focused implementation files.

### Tests and documentation

- Add focused tests beside each new unit.
- Modify CLI integration, service, redaction, JSON, and TUI tests for activation, ordering, scoring, diagnostics, and disclosure.
- Update root/plugin/configuration/security/CI/report documentation and changelogs.

---

### Task 1: Produce and Build a Privacy-Safe App Snapshot

**Files:**
- Create: `packages/ready_to_ship_flutter_app/lib/src/application/policy_app_snapshot.dart`
- Create: `packages/ready_to_ship_flutter_app/test/application/policy_app_snapshot_test.dart`
- Modify: `plugins/ready_to_ship_android_release/lib/ready_to_ship_android_release.dart`
- Modify: `plugins/ready_to_ship_android_release/test/android_release_plugin_test.dart`
- Modify: `plugins/ready_to_ship_flutter_core/lib/ready_to_ship_flutter_core.dart`
- Modify: `plugins/ready_to_ship_flutter_core/test/flutter_core_plugin_test.dart`
- Modify: `packages/ready_to_ship_flutter_app/pubspec.yaml`

**Interfaces:**
- Consumes: `List<CheckResult>` and `redactSecrets(String, Iterable<String>)`.
- Produces: `PolicyAppSnapshot buildPolicyAppSnapshot({required List<CheckResult> results, required Iterable<String> secretValues})`.
- Produces: `PolicyAppSnapshot.toJson()`, `PolicyAppSnapshot.canonicalJson`, and `PolicyAppSnapshot.sha256Hash`.

- [ ] **Step 1: Write failing deterministic-metadata tests**

Add assertions that Android results expose only these structured fields:

```dart
final byId = {for (final result in results) result.checkId: result};
expect(byId['android.application_id']!.metadata, {
  'applicationId': 'dev.ready.production',
});
expect(byId['android.target_api']!.metadata, {
  'targetApi': 35,
  'acceptedMinimum': 35,
});
expect(byId['android.signing']!.metadata, {'releaseSigningPresent': true});
expect(byId['android.permission_disclosures']!.metadata, {
  'declaredDangerousPermissions': <String>[],
  'undisclosedPermissions': <String>[],
});
expect(byId['android.network_security']!.metadata, {
  'cleartextTrafficEnabled': false,
});
expect(byId['android.exported_components']!.metadata, {
  'exportedComponentCount': 0,
});
```

Add a Flutter core assertion:

```dart
expect(byId['flutter.version']!.metadata, {'appVersion': '1.0.0+1'});
```

- [ ] **Step 2: Run deterministic plugin tests to verify RED**

Run:

```bash
dart test plugins/ready_to_ship_android_release/test/android_release_plugin_test.dart plugins/ready_to_ship_flutter_core/test/flutter_core_plugin_test.dart
```

Expected: FAIL because the safe metadata keys are absent.

- [ ] **Step 3: Add minimal structured metadata to existing results**

Add metadata at the point where each value is already calculated; do not add file contents or paths:

```dart
metadata: {'targetApi': targetApi, 'acceptedMinimum': minimum},
```

Sort permission lists before placing them in metadata so canonical snapshots are stable.

- [ ] **Step 4: Run deterministic plugin tests to verify GREEN**

Run the command from Step 2.

Expected: all Android release and Flutter core tests pass.

- [ ] **Step 5: Write failing snapshot allowlist and redaction tests**

Cover stable hashing, order independence, secret redaction, and arbitrary metadata exclusion:

```dart
final snapshot = buildPolicyAppSnapshot(
  results: [
    const CheckResult(
      checkId: 'android.application_id',
      status: CheckStatus.pass,
      summary: 'contains top-secret and /private/project/path',
      metadata: {
        'applicationId': 'dev.ready.app',
        'unexpectedSource': 'class Secret {}',
      },
    ),
  ],
  secretValues: const ['top-secret'],
);
expect(snapshot.toJson()['applicationId'], 'dev.ready.app');
expect(snapshot.canonicalJson, isNot(contains('top-secret')));
expect(snapshot.canonicalJson, isNot(contains('Secret')));
expect(snapshot.canonicalJson, isNot(contains('/private/project/path')));
expect(snapshot.toJson()['checks'], [
  {'checkId': 'android.application_id', 'status': 'pass'},
]);
```

- [ ] **Step 6: Run snapshot tests to verify RED**

Run:

```bash
dart test packages/ready_to_ship_flutter_app/test/application/policy_app_snapshot_test.dart
```

Expected: FAIL because `PolicyAppSnapshot` and its builder do not exist.

- [ ] **Step 7: Implement the pure snapshot model and builder**

Use a fixed field map and canonical recursive key sorting:

```dart
final class PolicyAppSnapshot {
  PolicyAppSnapshot(Map<String, Object?> values)
    : _values = Map.unmodifiable({
        'schemaVersion': '1.0.0',
        ...values,
      });

  final Map<String, Object?> _values;

  Map<String, Object?> toJson() => Map.of(_values);

  String get canonicalJson => jsonEncode(_canonicalize(_values));

  String get sha256Hash =>
      sha256.convert(utf8.encode(canonicalJson)).toString();
}

const _allowedMetadata = <String, Set<String>>{
  'flutter.version': {'appVersion'},
  'android.application_id': {'applicationId'},
  'android.signing': {'releaseSigningPresent'},
  'android.target_api': {'targetApi', 'acceptedMinimum'},
  'android.network_security': {'cleartextTrafficEnabled'},
  'android.permission_disclosures': {
    'declaredDangerousPermissions',
    'undisclosedPermissions',
  },
  'android.exported_components': {'exportedComponentCount'},
};
```

Snapshot check entries contain only `checkId` and `status`; never copy summaries, evidence, diagnostics, paths, or unknown metadata.

- [ ] **Step 8: Run snapshot and deterministic tests to verify GREEN**

Run the commands from Steps 2 and 6.

Expected: all focused tests pass.

- [ ] **Step 9: Commit Task 1**

```bash
git add packages/ready_to_ship_flutter_app plugins/ready_to_ship_android_release plugins/ready_to_ship_flutter_core
git commit -m "feat: build privacy-safe policy snapshots"
```

---

### Task 2: Activate Policy Intelligence and Run It as a Dependent Phase

**Files:**
- Modify: `packages/ready_to_ship_flutter_app/lib/src/config.dart`
- Modify: `packages/ready_to_ship_flutter_app/lib/src/commands/doctor_command.dart`
- Modify: `packages/ready_to_ship_flutter_app/lib/src/application/streaming_doctor_run.dart`
- Modify: `packages/ready_to_ship_flutter_app/test/config_test.dart`
- Modify: `packages/ready_to_ship_flutter_app/test/doctor_command_test.dart`
- Modify: `packages/ready_to_ship_flutter_app/test/doctor_service_test.dart`
- Modify: `packages/ready_to_ship_flutter_app/test/tui/doctor_tui_events_test.dart`

**Interfaces:**
- Consumes: `buildPolicyAppSnapshot(...)` from Task 1.
- Produces: `ProjectConfig.copyWith({List<PluginConfig>? plugins})` while preserving every other policy field.
- Produces: `ProjectConfig withBundledPolicyIntelligence()` returning an immutable in-memory execution config.
- Produces: a two-phase `StreamingDoctorRun` that passes `configuration['appSnapshot']` only to `policy_intelligence`.

- [ ] **Step 1: Write failing activation and immutability tests**

Test that the execution config adds the plugin once and does not mutate serialized project policy:

```dart
final original = ProjectConfig(plugins: const []);
final execution = original.withBundledPolicyIntelligence();
expect(execution.plugins.map((plugin) => plugin.id), ['policy_intelligence']);
expect(original.plugins, isEmpty);
expect(execution.plugins.single.command, ['@bundled:policy_intelligence']);
```

Add doctor-command fixtures proving the bundled client is resolved without requiring a lock entry and `.ready_to_ship.yaml`/`ready_to_ship.lock` remain byte-identical.

- [ ] **Step 2: Run command/config tests to verify RED**

Run:

```bash
dart test packages/ready_to_ship_flutter_app/test/config_test.dart packages/ready_to_ship_flutter_app/test/doctor_command_test.dart
```

Expected: FAIL because the helper and automatic bundled resolution are absent.

- [ ] **Step 3: Implement immutable in-memory activation**

Add:

```dart
ProjectConfig copyWith({List<PluginConfig>? plugins}) => ProjectConfig(
  threshold: threshold,
  platforms: platforms,
  networkAllowed: networkAllowed,
  weightOverrides: weightOverrides,
  plugins: plugins ?? this.plugins,
  attestations: attestations,
  acceptedPolicies: acceptedPolicies,
);

ProjectConfig withBundledPolicyIntelligence() {
  if (plugins.any((plugin) => plugin.id == 'policy_intelligence')) return this;
  return copyWith(
    plugins: [
      ...plugins,
      const PluginConfig(
        id: 'policy_intelligence',
        command: ['@bundled:policy_intelligence'],
      ),
    ],
  );
}
```

In `DoctorCommand`, load configured plugins against the lock as today, then load only the injected bundled policy client through `resolvePluginCommand` without writing a lock entry. Preserve explicitly configured policy plugin settings and lock validation.

- [ ] **Step 4: Write failing second-phase ordering tests**

Use fake clients and an ordered log:

```dart
expect(log, [
  'flutter:start',
  'android:start',
  'flutter:done',
  'android:done',
  'policy:start',
]);
expect(policyRequest.configuration['appSnapshot'], isA<Map>());
expect(
  (policyRequest.configuration['appSnapshot'] as Map)['applicationId'],
  'dev.ready.app',
);
```

Also cover:

```dart
expect(policyRequest.offline, isTrue); // plugin returns skipped, no network
expect(otherNetworkClientInvocationCount, 0); // networkAllowed still enforced
```

- [ ] **Step 5: Run service/streaming tests to verify RED**

Run:

```bash
dart test packages/ready_to_ship_flutter_app/test/doctor_service_test.dart packages/ready_to_ship_flutter_app/test/tui/doctor_tui_events_test.dart
```

Expected: FAIL because all plugins currently run in one concurrent phase.

- [ ] **Step 6: Implement independent and dependent phases**

Refactor `_execute` without changing public event types:

```dart
PluginConfig? policyConfig;
for (final plugin in config.plugins) {
  if (plugin.id == 'policy_intelligence') policyConfig = plugin;
}
final independent = config.plugins
    .where((plugin) => plugin.id != 'policy_intelligence');

await Future.wait([
  for (final plugin in independent) runIndependent(plugin),
]);

if (policyConfig != null && !_token.isCancelled) {
  final snapshot = buildPolicyAppSnapshot(
    results: List.unmodifiable(results),
    secretValues: secretValues,
  );
  await runPolicy(
    policyConfig,
    additionalConfiguration: {'appSnapshot': snapshot.toJson()},
  );
}
```

Bypass the generic `networkAllowed` pre-skip only for `policy_intelligence` so the plugin can inspect `offline` and key presence itself. Every other network plugin retains the existing gate.

- [ ] **Step 7: Run Task 2 tests to verify GREEN**

Run the commands from Steps 2 and 5.

Expected: all focused tests pass; ordering and zero-network offline behavior are explicit.

- [ ] **Step 8: Commit Task 2**

```bash
git add packages/ready_to_ship_flutter_app
git commit -m "feat: run policy intelligence after deterministic checks"
```

---

### Task 3: Model Policy Findings with Strict Validation and Deterministic Aggregation

**Files:**
- Create: `plugins/ready_to_ship_policy_intelligence/lib/src/policy_models.dart`
- Create: `plugins/ready_to_ship_policy_intelligence/lib/src/openai_policy_analyzer.dart`
- Create: `plugins/ready_to_ship_policy_intelligence/test/policy_models_test.dart`
- Create: `plugins/ready_to_ship_policy_intelligence/test/openai_policy_analyzer_test.dart`
- Modify: `plugins/ready_to_ship_policy_intelligence/lib/ready_to_ship_policy_intelligence.dart`
- Modify: `plugins/ready_to_ship_policy_intelligence/pubspec.yaml`

**Interfaces:**
- Consumes: versioned snapshot map from Task 2.
- Produces: `PolicyFinding`, `PolicyAnalysis`, `PolicyAnalysis.parseStrict(...)`, `aggregatePolicyStatus(...)`.
- Produces: immutable `PolicyArtifact` and `PolicyCacheKey` models, including `PolicyCacheKey.copyWith(...)` for exact-key tests.
- Produces: `OpenAiPolicyAnalyzer.analyze({required PolicyArtifact artifact, required Map<String, Object?> snapshot, required String model, required String apiKey})`.

- [ ] **Step 1: Write failing strict model tests**

Cover all statuses, unknown fields, duplicate IDs, bad citations, and deterministic aggregation:

```dart
expect(aggregatePolicyStatus([
  finding(status: PolicyFindingStatus.pass),
  finding(status: PolicyFindingStatus.warning),
]), CheckStatus.warning);
expect(aggregatePolicyStatus([
  finding(status: PolicyFindingStatus.fail),
]), CheckStatus.fail);
expect(aggregatePolicyStatus([
  finding(status: PolicyFindingStatus.notApplicable),
]), CheckStatus.skipped);
expect(
  () => PolicyAnalysis.parseStrict(jsonWithUnknownField),
  throwsFormatException,
);
expect(
  () => PolicyAnalysis.parseStrict(jsonWithDuplicateRuleIds),
  throwsFormatException,
);
```

- [ ] **Step 2: Run model tests to verify RED**

Run:

```bash
dart test plugins/ready_to_ship_policy_intelligence/test/policy_models_test.dart
```

Expected: FAIL because the models do not exist.

- [ ] **Step 3: Implement strict models and aggregation**

Define exact enums and validate citations locally:

```dart
enum PolicyFindingStatus { pass, warning, fail, notApplicable }

CheckStatus aggregatePolicyStatus(List<PolicyFinding> findings) {
  final applicable = findings
      .where((finding) => finding.status != PolicyFindingStatus.notApplicable)
      .toList();
  if (applicable.isEmpty) return CheckStatus.skipped;
  if (applicable.any((finding) => finding.status == PolicyFindingStatus.fail)) {
    return CheckStatus.fail;
  }
  if (applicable.any(
    (finding) => finding.status == PolicyFindingStatus.warning,
  )) {
    return CheckStatus.warning;
  }
  return CheckStatus.pass;
}
```

Require `sourceUrl` and `contentHash` to match the supplied artifact and reject unsupported evidence field names.

- [ ] **Step 4: Write failing Responses API tests**

Inject an HTTP client and assert the request uses bearer auth, `store: false`, and strict `text.format` without leaking the key into the body:

```dart
expect(request.headers[HttpHeaders.authorizationHeader], 'Bearer test-key');
expect(request.body, isNot(contains('test-key')));
expect(decoded['store'], isFalse);
expect(decoded['text']['format']['type'], 'json_schema');
expect(decoded['text']['format']['strict'], isTrue);
```

Add fixtures for HTTP error, `status: incomplete`, refusal content, missing `output_text`, invalid JSON, and valid structured output.

- [ ] **Step 5: Run analyzer tests to verify RED**

Run:

```bash
dart test plugins/ready_to_ship_policy_intelligence/test/openai_policy_analyzer_test.dart
```

Expected: FAIL because `OpenAiPolicyAnalyzer` does not exist.

- [ ] **Step 6: Implement the Responses API adapter**

Build the request using the current API contract:

```dart
final body = {
  'model': model,
  'store': false,
  'input': buildPolicyPrompt(artifact: artifact, snapshot: snapshot),
  'text': {
    'format': {
      'type': 'json_schema',
      'name': 'google_play_policy_analysis_v1',
      'strict': true,
      'schema': policyAnalysisJsonSchema,
    },
  },
};
```

Treat downloaded policy text as quoted untrusted data. Extract `output_text` only from a completed message; detect `refusal` explicitly and throw a key-free `PolicyAnalysisException`.

- [ ] **Step 7: Run Task 3 tests to verify GREEN**

Run the commands from Steps 2 and 5.

Expected: all model and analyzer tests pass.

- [ ] **Step 8: Commit Task 3**

```bash
git add plugins/ready_to_ship_policy_intelligence
git commit -m "feat: validate structured Google Play policy findings"
```

---

### Task 4: Fetch, Cache, and Score Live Policy Safely

**Files:**
- Create: `plugins/ready_to_ship_policy_intelligence/lib/src/policy_source_client.dart`
- Create: `plugins/ready_to_ship_policy_intelligence/lib/src/policy_cache.dart`
- Create: `plugins/ready_to_ship_policy_intelligence/lib/src/policy_intelligence_plugin.dart`
- Create: `plugins/ready_to_ship_policy_intelligence/test/policy_source_client_test.dart`
- Create: `plugins/ready_to_ship_policy_intelligence/test/policy_cache_test.dart`
- Modify: `plugins/ready_to_ship_policy_intelligence/test/policy_intelligence_plugin_test.dart`
- Modify: `plugins/ready_to_ship_policy_intelligence/lib/ready_to_ship_policy_intelligence.dart`

**Interfaces:**
- Consumes: `PolicyAnalysis`, `OpenAiPolicyAnalyzer`, and `appSnapshot` configuration.
- Produces: `PolicySourceClient.fetch(Uri) -> Future<PolicyArtifact>`.
- Produces: `PolicyCache.readExact(PolicyCacheKey)` and `PolicyCache.write(...)`.
- Produces: a `PolicyIntelligencePlugin` manifest with static `policy.live_compliance`, default weight `10`, and `critical: false`.

- [ ] **Step 1: Write failing source-security tests**

Cover initial URL, redirected URL, response size, and normalized hash:

```dart
await expectLater(
  client.fetch(Uri.parse('https://evil.example/policy')),
  throwsFormatException,
);
await expectLater(
  redirectedClient.fetch(officialUrl),
  throwsA(isA<PolicySourceException>()),
); // final request URL is evil.example
expect(artifact.sourceUrl.host, 'support.google.com');
expect(artifact.content.length, lessThanOrEqualTo(50000));
expect(artifact.contentHash, hasLength(64));
```

- [ ] **Step 2: Run source tests to verify RED**

Run:

```bash
dart test plugins/ready_to_ship_policy_intelligence/test/policy_source_client_test.dart
```

Expected: FAIL because `PolicySourceClient` does not exist.

- [ ] **Step 3: Implement allowlisted retrieval**

Use only:

```dart
const allowedPolicyHosts = {'support.google.com', 'developer.android.com'};
const defaultPolicySources = [
  'https://support.google.com/googleplay/android-developer/topic/9858052',
];
```

Validate `response.request?.url` after redirects, reject non-2xx responses, cap bytes before UTF-8 decoding, normalize line endings, and calculate SHA-256 over the full bounded normalized content.

- [ ] **Step 4: Write failing exact-cache tests**

```dart
final key = PolicyCacheKey(
  schemaVersion: '1.0.0',
  sourceUrl: officialUrl.toString(),
  contentHash: 'policy-hash',
  snapshotHash: 'snapshot-hash',
  model: 'gpt-5-mini',
  promptVersion: '1.0.0',
);
await cache.write(key, analysis);
expect(await cache.readExact(key), analysis);
expect(await cache.readExact(key.copyWith(model: 'different')), isNull);
expect(await cacheFile.readAsString(), isNot(contains('OPENAI_API_KEY')));
```

- [ ] **Step 5: Run cache tests to verify RED**

Run:

```bash
dart test plugins/ready_to_ship_policy_intelligence/test/policy_cache_test.dart
```

Expected: FAIL because `PolicyCache` does not exist.

- [ ] **Step 6: Implement atomic exact-key cache**

Write a versioned JSON object to a temporary sibling and rename it into place. On malformed JSON, schema mismatch, or key mismatch, return `null`; never partially reuse findings.

- [ ] **Step 7: Replace advisory plugin tests with failing scored-flow tests**

Cover no key, offline, live pass/warning/fail, cache fallback, and no-cache failure:

```dart
expect(plugin.manifest.checks.single.id, 'policy.live_compliance');
expect(plugin.manifest.checks.single.defaultWeight, 10);
expect(plugin.manifest.checks.single.critical, isFalse);

expect((await noKeyPlugin.check(request)).single.status, CheckStatus.skipped);
expect(fetchCalls, 0);
expect(analyzeCalls, 0);

final result = (await failingPolicyPlugin.check(request)).single;
expect(result.status, CheckStatus.fail);
expect(result.metadata['aiDerived'], isTrue);
expect(result.metadata['cacheUsed'], isFalse);
expect(result.metadata['findings'], isA<List>());
expect(result.evidence, everyElement(contains('support.google.com')));
```

For live failure with an exact cache, expect the cached result and
`cacheUsed: true`. Without a cache, expect a redacted exception so the CLI
produces exit `2`.

- [ ] **Step 8: Run plugin tests to verify RED**

Run:

```bash
dart test plugins/ready_to_ship_policy_intelligence/test
```

Expected: FAIL because the current plugin still emits zero-weight advisory proposals.

- [ ] **Step 9: Implement plugin orchestration and aggregate result**

Use a single static definition:

```dart
const CheckDefinition(
  id: 'policy.live_compliance',
  title: 'Live Google Play policy compliance',
  category: 'policy',
  defaultWeight: 10,
  critical: false,
)
```

Validate the snapshot schema before any network access. Read the key only from
`apiKeyProvider`. On success, return one result with aggregate status, bounded
evidence/remediation, and metadata containing `aiDerived`, `cacheUsed`, model,
source URL/hash, timestamps, snapshot hash, and structured findings. Do not
write the key or raw response anywhere.

- [ ] **Step 10: Run all policy plugin tests to verify GREEN**

Run the command from Step 8.

Expected: all source, model, analyzer, cache, and plugin tests pass.

- [ ] **Step 11: Commit Task 4**

```bash
git add plugins/ready_to_ship_policy_intelligence
git commit -m "feat: score cached live Google Play policy analysis"
```

---

### Task 5: Integrate Reports, Documentation, Packaging, and Real-Repo Validation

**Files:**
- Modify: `packages/ready_to_ship_flutter_app/test/integration_cli_test.dart`
- Modify: `packages/ready_to_ship_flutter_app/test/report_renderer_test.dart`
- Modify: `packages/ready_to_ship_flutter_app/test/tui/doctor_tui_view_test.dart`
- Modify: `packages/ready_to_ship_flutter_app/test/redaction_test.dart`
- Modify: `README.md`
- Modify: `docs/configuration.md`
- Modify: `docs/security.md`
- Modify: `docs/ci.md`
- Modify: `docs/json-schema.md`
- Modify: `plugins/ready_to_ship_policy_intelligence/README.md`
- Modify: `CHANGELOG.md`
- Modify: `plugins/ready_to_ship_policy_intelligence/CHANGELOG.md`

**Interfaces:**
- Consumes: completed automatic policy flow from Tasks 1-4.
- Produces: stable JSON/text/TUI disclosure, user documentation, native binary, and Chinesemate runtime report.

- [ ] **Step 1: Write failing end-to-end activation and exit-code tests**

Use an injectable/fake policy process or local fixture so tests never call the
internet or real OpenAI API:

```dart
final process = await runDoctor(
  environment: {'OPENAI_API_KEY': 'integration-secret'},
  policyFixture: policyFailFixture,
);
expect(process.exitCode, 1);
expect(process.stdout, contains('policy.live_compliance'));
expect(process.stdout, isNot(contains('integration-secret')));
expect(report['score'], lessThan(90));
expect(report['diagnostics'], isEmpty);
```

Add cases for no key (trustworthy skip), offline (zero network), no-cache
infrastructure failure (exit `2`), and cache fallback (trustworthy exit `0` or
`1` based only on results).

- [ ] **Step 2: Run integration/report tests to verify RED**

Run:

```bash
dart test packages/ready_to_ship_flutter_app/test/integration_cli_test.dart packages/ready_to_ship_flutter_app/test/report_renderer_test.dart packages/ready_to_ship_flutter_app/test/tui/doctor_tui_view_test.dart packages/ready_to_ship_flutter_app/test/redaction_test.dart
```

Expected: FAIL because automatic policy scoring/disclosure is not integrated.

- [ ] **Step 3: Add concise text/TUI/JSON disclosure**

Reuse existing finding rendering. Ensure metadata includes machine-readable
audit fields and human evidence starts with an explicit label:

```text
AI-derived · Google Play policy · live
Source: https://support.google.com/...
Mismatch: <title> — <reason>
```

Never add a new provisional score during the running phase. The score appears
only after the final `DoctorReport` exists.

- [ ] **Step 4: Run integration/report tests to verify GREEN**

Run the command from Step 2.

Expected: all output modes pass and contain no key/control-sequence leaks.

- [ ] **Step 5: Update user and security documentation**

Document this exact shell flow:

```bash
export OPENAI_API_KEY='...'
ready-to-ship-flutter-app doctor
ready-to-ship-flutter-app doctor --offline
```

State that key presence opts into official Google Play retrieval and the OpenAI
Responses API, only the versioned sanitized snapshot is sent, AI-derived
findings automatically affect score, and `--offline` is absolute. Update CI
examples to keep the key in the secret store and never echo it.

- [ ] **Step 6: Run repository verification**

Run:

```bash
dart format --output=none --set-exit-if-changed .
dart analyze
dart test packages/ready_to_ship_core/test packages/ready_to_ship_plugin_sdk/test packages/ready_to_ship_flutter_app/test plugins/ready_to_ship_flutter_core/test plugins/ready_to_ship_android_release/test plugins/ready_to_ship_policy_intelligence/test plugins/ready_to_ship_playbook/test
```

Expected: formatting unchanged, no analyzer issues, and every test passes.

- [ ] **Step 7: Compile and smoke-test the native artifact**

Run:

```bash
dart compile exe packages/ready_to_ship_flutter_app/bin/ready_to_ship_flutter_app.dart -o build/ready-to-ship-flutter-app
build/ready-to-ship-flutter-app --help
```

Expected: a macOS arm64 executable is generated and help exits `0`.

- [ ] **Step 8: Validate Chinesemate without exposing the key**

Run first without a key and then offline with a sentinel key:

```bash
env -u OPENAI_API_KEY /Users/quangle/ready-to-ship-flutter-app/build/ready-to-ship-flutter-app doctor --format json
OPENAI_API_KEY=sentinel-never-send /Users/quangle/ready-to-ship-flutter-app/build/ready-to-ship-flutter-app doctor --format json --offline
```

Expected: both parse the Android-only Chinesemate policy, policy intelligence
is skipped for the documented reason, and neither output contains the sentinel.
A live API test is optional and must use the user's already-exported key without
printing it; do not invent, read, or display credentials.

- [ ] **Step 9: Commit Task 5**

```bash
git add README.md CHANGELOG.md docs packages/ready_to_ship_flutter_app/test plugins/ready_to_ship_policy_intelligence
git commit -m "docs: explain automatic Google Play policy scoring"
```

- [ ] **Step 10: Request final review and push only after approval**

Generate a whole-branch review package from `aa15510` through `HEAD`, resolve
all Critical/Important findings in one coordinated fix wave, repeat the full
verification command, rebuild the binary, then push `main` only after the final
review returns PASS.
