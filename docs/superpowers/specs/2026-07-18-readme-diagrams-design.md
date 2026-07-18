# README Diagrams Design

## Goal

Add concise Mermaid diagrams to the root README so that users can understand how a `doctor` run produces a verdict and contributors can understand the workspace boundaries.

## Audience

The diagrams serve both CLI users and project contributors. They should explain the common path without replacing the detailed architecture documentation.

## Design

Add two diagrams:

1. **Doctor logic flow** — show configuration and lock validation, plugin loading, concurrent deterministic checks, the optional policy-intelligence pass over a privacy-safe snapshot, deterministic scoring, presentation selection, and stable exit codes.
2. **Workspace architecture** — show the CLI/composition and presentation adapters, application orchestration, core domain, versioned plugin SDK, process boundary, and official or third-party plugins. Arrows must reflect the inward dependency rule and make clear that presentation cannot change scoring or verdicts.

Use Mermaid embedded directly in Markdown so the diagrams remain reviewable, editable, and natively rendered by GitHub. Keep node labels short and include brief prose around each diagram for accessibility and context.

## Placement

Place a `How doctor works` section after the exit-code documentation, where users have already learned the command and its outputs. Place an `Architecture` section before `Documentation`, where contributors can transition to the detailed architecture guide.

## Accuracy Constraints

- Non-policy plugins execute concurrently.
- Policy intelligence, when enabled, executes after deterministic checks and receives a privacy-safe snapshot.
- Policy proposals remain advisory and do not affect scoring until accepted.
- The report is calculated before TUI, plain-text, or JSON presentation.
- Exit code `0` means ready, `1` means a trustworthy not-ready report, and `2` means a trustworthy verdict could not be produced.
- Core policy does not depend on I/O, CLI frameworks, terminal frameworks, or plugin implementations.

## Verification

- Compare every node and edge with the current orchestration, scoring, process client, and presentation-selection code.
- Check Mermaid syntax using an available renderer or parser.
- Review the final README diff for readability and duplication with `docs/architecture.md`.
