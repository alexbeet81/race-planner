# Design snapshot

A copy of Page 1 of the design canvas, the "· UI: timing board" boards (ADR 0004). The app's look must match these
files. They are prototypes: their sample data and their script blocks are not the spec, only what they show.

Canvas: https://claude.ai/artifact/MwdcyNKA6NpuHNmEeUzEPJ
Snapshot of canvas version: `1797083614-d1ef` (taken 2026-12-12)

| Board file | Canvas board | App page |
|---|---|---|
| `Main-TimingBoard.dc.html` | A · Schedule, Plan mode | Schedule, desktop (header, tabs, planning grid, race day) |
| `Timeline-TimingBoard.dc.html` | B · Availability | Availability Lanes, desktop |
| `Wizard-TimingBoard.dc.html` | E · New Race wizard | New Race wizard and the Share page |
| `MobilePlan-TimingBoard.dc.html` | H · Schedule (phone) | Schedule, phone |
| `MobileTimeline-TimingBoard.dc.html` | I · Availability (phone) | Availability Lanes, phone |

`canvas.json` is the canvas's board list; boards without a `page` key are on Page 1. The files load `./support.js`,
the canvas runtime, which is not copied: read them as markup with inline styles.

Where the app has something the canvas doesn't (edit lock messages, the Share Link panel, Remembered Races), the app
keeps it, styled to match these boards.

## Updating

Nothing syncs this folder. After changing the canvas, run `/snapshot-design` in a Claude session that has the
claude.ai artifacts connector; it copies the boards here, updates the version above and says what changed.
