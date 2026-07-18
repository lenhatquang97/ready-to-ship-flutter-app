# README Diagrams Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add two concise Mermaid diagrams to the root README that explain the doctor execution flow to users and the workspace architecture to contributors.

**Architecture:** The README will contain a runtime flowchart near the command and exit-code documentation and a dependency-oriented architecture flowchart near the contributor documentation. Both diagrams will summarize current behavior and link readers toward `docs/architecture.md` for deeper detail.

**Tech Stack:** GitHub-flavored Markdown, Mermaid flowcharts, Dart workspace source as the accuracy reference.

## Global Constraints

- Use Mermaid embedded directly in Markdown.
- Non-policy plugins execute concurrently.
- Policy intelligence, when enabled, executes after deterministic checks and receives a privacy-safe snapshot.
- Policy proposals remain advisory and do not affect scoring until accepted.
- Reports are calculated before TUI, plain-text, or JSON presentation.
- Exit codes remain `0` for ready, `1` for a trustworthy not-ready result, and `2` when a trustworthy verdict cannot be produced.
- Core policy must be shown as independent of I/O, CLI frameworks, terminal frameworks, and plugin implementations.
- Do not modify the unrelated policy-intelligence working-tree changes.

---

### Task 1: Document the doctor runtime flow

**Files:**
- Modify: `README.md`, immediately after the exit-code list
- Reference: `packages/ready_to_ship_flutter_app/lib/src/commands/doctor_command.dart`
- Reference: `packages/ready_to_ship_flutter_app/lib/src/application/streaming_doctor_run.dart`
- Reference: `packages/ready_to_ship_core/lib/src/domain/scoring.dart`

**Interfaces:**
- Consumes: Current CLI validation, plugin scheduling, scoring, presentation-selection, and exit-code behavior.
- Produces: A user-facing `How doctor works` Mermaid flowchart.

- [x] **Step 1: Add the runtime explanation and diagram**

Insert a `## How doctor works` section after the exit-code list. The Mermaid flowchart must show:

```text
doctor command
  -> validate config and lock
  -> load locked plugin manifests
  -> run deterministic plugins concurrently
  -> optional privacy-safe snapshot and policy-intelligence pass
  -> calculate weighted score and critical-failure verdict
  -> select TUI, plain text, or JSON presentation
  -> return stable exit code
```

Add a direct failure path from validation or execution errors to exit code `2`. Label policy intelligence as advisory so readers do not infer that AI directly changes the score.

- [x] **Step 2: Check the runtime diagram against source**

Run:

```bash
sed -n '1,240p' packages/ready_to_ship_flutter_app/lib/src/commands/doctor_command.dart
sed -n '1,240p' packages/ready_to_ship_flutter_app/lib/src/application/streaming_doctor_run.dart
sed -n '1,140p' packages/ready_to_ship_core/lib/src/domain/scoring.dart
```

Expected: validation occurs before execution; deterministic plugins are collected in a `Future.wait`; policy intelligence runs afterward; `calculateReport` precedes presentation; exit codes match the README list.

### Task 2: Document workspace architecture

**Files:**
- Modify: `README.md`, immediately before `## Documentation`
- Reference: `docs/architecture.md`
- Reference: `pubspec.yaml`

**Interfaces:**
- Consumes: Workspace packages, plugin process boundary, and Clean Architecture dependency rules.
- Produces: A contributor-facing `Architecture` Mermaid flowchart and link to the detailed architecture guide.

- [x] **Step 1: Add the architecture explanation and diagram**

Insert a `## Architecture` section before `## Documentation`. The diagram must distinguish these responsibilities:

```text
CLI and composition -> application orchestration -> core domain
presentation adapters -> core domain
application orchestration -> versioned plugin SDK
core domain -> versioned plugin SDK models
official and third-party plugin processes -> versioned plugin SDK
process/filesystem/terminal adapters -> application ports
```

Use a visible process-boundary label between the host application and plugins. State in prose that dependencies point inward and presentation cannot alter scoring or verdicts. Link to `docs/architecture.md` for the full dependency and testing rules.

- [x] **Step 2: Check the architecture diagram against workspace boundaries**

Run:

```bash
sed -n '1,220p' docs/architecture.md
sed -n '1,100p' pubspec.yaml
```

Expected: every displayed workspace unit exists, official plugins depend on the SDK, and the core has no framework or I/O dependency in the diagram.

### Task 3: Verify Markdown and Mermaid quality

**Files:**
- Verify: `README.md`

**Interfaces:**
- Consumes: Both README Mermaid blocks.
- Produces: Syntax-checked, readable documentation with no unrelated edits.

- [x] **Step 1: Run repository and whitespace checks**

Run:

```bash
git diff --check
git diff -- README.md
```

Expected: no whitespace errors; the README diff contains exactly two new sections with two Mermaid blocks.

- [x] **Step 2: Parse or render the Mermaid blocks**

If a local Mermaid CLI is already available, extract and render both blocks. Otherwise validate the blocks with an available Mermaid parser without installing new project dependencies.

Expected: both Mermaid blocks parse without syntax errors.

- [x] **Step 3: Confirm unrelated changes are untouched**

Run:

```bash
git status --short
git diff -- plugins/ready_to_ship_policy_intelligence
```

Expected: README and plan changes are separable from the pre-existing policy-intelligence modifications, and no policy-intelligence file was edited by this task.
