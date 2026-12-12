# TASK

Merge the following branches into the current branch, one at a time, in the order listed:

{{BRANCHES}}

For each branch:

1. Run `git merge --no-ff --no-edit <branch>`, so each branch lands as exactly one merge commit.
2. If there are merge conflicts, resolve them intelligently by reading both sides and choosing the correct resolution, then finish that same merge with `git add` and `git commit --no-edit`.
3. If you can't resolve a branch's conflicts, run `git merge --abort` and move on to the next branch.

Make no other commits: no summary commit, and no fixes outside a merge. Each merge commit later becomes one stacked PR.

Don't close, label or comment on any issue: Sandcastle does that after you finish.

Once you've merged everything you can, output <promise>COMPLETE</promise>.
