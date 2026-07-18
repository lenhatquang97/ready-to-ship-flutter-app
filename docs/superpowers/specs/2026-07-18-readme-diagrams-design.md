# README diagrams design

## Goal

Help Flutter developers quickly understand why the CLI exists and how a doctor run works, while giving contributors an accurate overview of the internal architecture.

## Design

Add three compact Mermaid diagrams to the root `README.md`:

1. **Problems the CLI solves** — show fragmented Android, iOS, quality, and manual release evidence converging into one deterministic, CI-safe verdict.
2. **How it works** — show committed configuration and lock data flowing through concurrent versioned plugins, deterministic scoring, presentation selection, and stable exit codes.
3. **Architecture** — show dependency direction across CLI composition and presentation, application orchestration, the framework-free core, the versioned plugin SDK, and subprocess plugins.

The first two diagrams are user-oriented. The third is contributor-oriented. Each diagram uses a different direction suited to its content, short node labels, and no styling that depends on color.

## Placement

- Place the problem diagram after the introductory paragraphs so readers understand the value before installation.
- Place the execution diagram after the CI examples and before exit codes, where it explains both interactive and automated output.
- Place the architecture diagram in the Documentation section, immediately before links to deeper reference material.

## Accuracy constraints

- Configuration and lock files determine enabled plugin commands and compatible versions.
- Plugins run as subprocesses through the versioned SDK protocol and may execute concurrently.
- Scoring and verdict calculation happen before presentation.
- TUI, plain text, and JSON are presentation choices over the same report.
- Exit codes remain `0` for ready, `1` for a trustworthy not-ready report, and `2` when a trustworthy verdict cannot be produced.
- The CLI diagnoses release readiness; it does not submit applications or autonomously modify the project.

## Verification

- Preview the README structure as rendered Markdown.
- Compare diagram claims with the current command, streaming run, plugin client, scoring, and architecture implementation.
- Check Mermaid syntax and run the repository's documentation-safe validation commands.
