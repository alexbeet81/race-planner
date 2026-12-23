# Design snapshot

A copy of the design canvas's boards for the app (ADR 0004), listed below. The app's look must match these files. They are prototypes: their sample data and their script blocks are not the spec, only what they show.

Canvas: https://claude.ai/artifact/MwdcyNKA6NpuHNmEeUzEPJ
Snapshot of canvas version: `1798026137-0bd6` (taken 2026-12-23)

| Board file | Canvas board | App page |
|---|---|---|
| `Main-TimingBoard.dc.html` | A · Schedule, Plan mode | Schedule, desktop (header, tabs, planning grid, race day) |
| `Availability-Redesign.dc.html` | Availability redesign (page of the same name) | Availability Lanes, desktop: Set Availability and Edit Stints |
| `Wizard-TimingBoard.dc.html` | E · New Race wizard | New Race wizard and the Share page |
| `MobilePlan-TimingBoard.dc.html` | H · Schedule (phone) | Schedule, phone |
| `MobileTimeline-TimingBoard.dc.html` | I · Availability (phone) | Availability Lanes, phone |

`canvas.json` is the canvas's full board list; only the boards in the table are the design. The files load `./support.js`,
the canvas runtime, which is not copied: read them as markup with inline styles.

Where the app has something the canvas doesn't (edit lock messages, the Share Link panel, Remembered Races), the app
keeps it, styled to match these boards.

## Screenshots

`screenshots/` shows the Availability redesign as the canvas draws it, at 1440 × 900. Look at these first, then take
exact sizes, colours and text from the board file.

| Screenshot | Shows |
|---|---|
| `availability-redesign-1-set-availability.png` | Set Availability, which the page opens in |
| `availability-redesign-2-edit-stints.png` | Edit Stints, with Stint 9 selected |
| `availability-redesign-3-dragging-a-stint.png` | Stint 5 dragged over a Driver who is open for it |
| `availability-redesign-4-unassign-all.png` | The Unassign all Stints dialog |

The Availability redesign board departs from the app in these ways, and the app wins:

- Its race header is shorthand. The header and tabs are the ones on `Main-TimingBoard.dc.html`.
- "Race Link" is **Share Link**, "In-game time" is **Time of Day**, and "Painting" is "Setting" (`GLOSSARY.md`).
- It counts half-hours still to fill; the app counts hours.

## Updating

Nothing syncs this folder. After changing the canvas, run `/snapshot-design` in a Claude session that has the
claude.ai artifacts connector; it copies the boards here, updates the version above and says what changed.
