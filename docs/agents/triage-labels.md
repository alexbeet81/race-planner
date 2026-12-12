# Triage Labels

The skills speak in terms of five canonical triage roles. This file maps those roles to the actual label strings used in this repo's issue tracker.

| Label in mattpocock/skills | Label in our tracker | Meaning                                  |
| -------------------------- | -------------------- | ---------------------------------------- |
| `needs-triage`             | `needs-triage`       | Maintainer needs to evaluate this issue  |
| `needs-info`               | `needs-info`         | Waiting on reporter for more information |
| `ready-for-agent`          | `ready-for-agent`    | Fully specified, ready for an AFK agent  |
| `ready-for-human`          | `ready-for-human`    | Requires human implementation            |
| `wontfix`                  | `wontfix`            | Will not be actioned                     |

Sandcastle (`.sandcastle/main.mts`) also uses `in-progress`. It swaps `ready-for-agent` for it while it works on an issue, so a second run skips that issue. It puts `ready-for-agent` back if the work fails or doesn't merge. An issue that ends with no new commits keeps `in-progress` and gets a comment asking a human to check it. If a run is killed or crashes part-way, swap the labels back by hand.

Once Sandcastle merges an issue's branch, it swaps `in-progress` for `in-stack` and leaves the issue open: the issue is merged into an integration branch (`integrate/<spec>`) and waits for its stacked PR. That PR carries `Closes #N`, so the issue closes when it reaches `main`.

When a skill mentions a role (e.g. "apply the AFK-ready triage label"), use the corresponding label string from this table.

Edit the "Label in our tracker" column to match whatever vocabulary you actually use.
