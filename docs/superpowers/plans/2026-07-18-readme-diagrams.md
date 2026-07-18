# README Diagrams Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add three simple, accurate Mermaid diagrams to the root README for Flutter developers and contributors.

**Architecture:** Keep all visual documentation inline in `README.md`. Present the product problem first, the doctor-run data flow near CI usage, and the internal package boundaries near the deeper documentation links.

**Tech Stack:** GitHub-flavored Markdown, Mermaid flowcharts, Git.

## Global Constraints

- Use three compact Mermaid diagrams with short labels and no color-dependent styling.
- Configuration and lock files determine enabled plugin commands and compatible versions.
- Plugins run as subprocesses through the versioned SDK protocol and may execute concurrently.
- Scoring and verdict calculation happen before presentation.
- TUI, plain text, and JSON present the same report.
- Preserve exit codes `0`, `1`, and `2` exactly as currently documented.
- Do not imply that the CLI submits applications or autonomously modifies the project.
- Do not stage or commit the unrelated untracked `.superpowers/` directory.

---

### Task 1: Add the README diagrams

**Files:**
- Modify: `README.md`
- Reference: `docs/superpowers/specs/2026-07-18-readme-diagrams-design.md`

**Interfaces:**
- Consumes: the existing README sections, current CLI behavior, and the approved design spec.
- Produces: a self-contained README whose Mermaid diagrams render on GitHub and link the product story to deeper architecture documentation.

- [ ] **Step 1: Add the problem diagram after the introduction**

Insert this section before `## Install and run`:

````markdown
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
````

- [ ] **Step 2: Add the doctor-run diagram after the CI examples**

Insert this section immediately before `Exit codes are stable:`:

````markdown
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
````

- [ ] **Step 3: Add the architecture diagram before documentation links**

Insert this subsection immediately after `## Documentation`:

````markdown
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
````

- [ ] **Step 4: Validate the edited README**

Run:

```bash
git diff --check -- README.md
rg -n '^```mermaid$|^flowchart |^```$' README.md
```

Expected: `git diff --check` exits with no output; `rg` lists three Mermaid opening fences, three `flowchart` declarations, and their closing fences among the README's other code fences.

- [ ] **Step 5: Verify only intended files are staged and amend the commit**

Run:

```bash
git status -sb
git diff -- README.md
git add README.md docs/superpowers/plans/2026-07-18-readme-diagrams.md
git diff --cached --check
git commit --amend --no-edit
```

Expected: `.superpowers/` remains untracked, the staged diff contains only the README, design spec, and implementation plan documentation additions, and the amended commit succeeds.

- [ ] **Step 6: Push the updated commit**

Run:

```bash
git push -u origin main
```

Expected: the remote `main` branch advances to the amended local commit and local `main` reports no ahead/behind divergence.
