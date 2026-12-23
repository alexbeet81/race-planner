# The committed design snapshot is the UI source of truth

The look of the app is designed on a claude.ai canvas (the boards listed in `docs/design/README.md`). The agents that build tickets run headless and cannot open it: they built the timing-board work from the issues' wording alone and said so, which is why the app drifted from the design. So the boards are copied into `docs/design/` and that copy is what the app must match. The canvas stays where the design is edited; `/snapshot-design` refreshes the copy and records the canvas version it came from.

## Considered Options

- **Link the canvas from each issue.** What we did; agents can't follow the link.
- **Paste markup into each issue.** Goes stale, and the issue template forbids snippets.
- **Give the sandbox the artifacts connector.** Needs the owner's claude.ai login inside every sandbox.

## Consequences

- A UI ticket cites the snapshot file and the canvas version it was audited against.
- Behaviour isn't taken from the snapshot: only layout, type, colour, spacing and copy. Where the app has a feature the
  canvas lacks, the app keeps it, styled to match.
- A canvas change reaches the app only after a re-snapshot is committed.
