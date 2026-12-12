# One edit at a time on Availability Lanes

Availability Lanes now change on screen the moment you press, before the server answers. If two people drag on the same lanes at once, their pages disagree, and a teammate's change can redraw the lanes under your pointer. So a Race's Availability Lanes take a lock for each edit: one drag, or one phone tap. The lock is one row per Race, taken by inserting it, so the first insert wins. It is held by a browser tab, not a Driver: there is no login (ADR 0001), and a Driver's name is only what a browser chose to say. While another tab holds it, every edit on the lanes is refused, single clicks in the Stint side panel included. The refused tab undoes what it drew and shows "Someone else is editing". A lock conflict is the only thing the server answers with 409.

## Considered Options

- **Last save wins, no lock.** Simplest, but an instant screen would show edits that a teammate's save then silently overwrites.
- **An editing session, as Atelier Planner does it.** There, the lock is taken on the first edit, kept alive by editing, and released after 30 s idle or by handing it over. Rejected because it locks teammates out for half a minute after one quick drag and needs handover requests. A lock for one edit lasts seconds.
- **One lock per lane or per Stint.** Rejected: an edit is so short that the narrower lock buys nothing, and it would need rules for edits that touch two lanes (dragging a Stint).
- **Locked per Driver.** Rejected: "You" is chosen, not proven, so any browser could claim a Driver that is already editing.

## Consequences

- **Taking the lock:** pressing down sends the lock request without waiting for the answer. Losing that race is rare and is undone.
- **Releasing the lock:**
  - The save releases it.
  - About 3 s after the tab's live connection drops, unless the tab used it again in that time.
  - Treated as stale after 10 s with no activity; a tab pings while the pointer is held down. A stale lock is cleared by the next tab that tries to take it, so it never blocks anyone.
- **Changes from elsewhere:** a tab that is mid-edit holds back incoming live refreshes until its edit has saved.
- **Two tabs in one browser** lock each other out like any two people.
