---
name: stack-prs
description: "Turn an integrate/<spec> branch into a stack of draft PRs, one per issue, with github/gh-stack."
disable-model-invocation: true
---

Turn the checked-out `integrate/<spec>` branch into a **stack** of small draft PRs, one per issue, so the owner reviews
each issue's change on its own. The repo is public: every branch and PR body is published.

## 1. Check the tools

Run `gh stack --help`. When it fails, tell the user to install the extension with
`gh extension install github/gh-stack`, and stop.

Then check: the current branch is `integrate/*`, the working tree is clean, and `git fetch origin main` succeeds.
When any check fails, say which and stop.

## 2. List the issue merges

```sh
git log --first-parent --merges --reverse --format='%H %s' origin/main..HEAD
```

Each line is one issue's merge, in the order it landed (`Merge branch 'sandcastle/issue-N'`). Take `N` from the
subject. When a subject names no issue, or HEAD has commits after the last merge, show them to the user and stop: every
layer must be exactly one issue's merge.

## 3. Create the stack branches

For the k-th merge, create `stack/NN-issue-N` at that merge commit, with `NN` as two digits from `01`:

```sh
git branch stack/01-issue-85 <sha>
```

Each merge's first parent is the merge before it, so each layer's diff against the one below is that issue's change,
conflict fixes from integration included. Keep the commits as they are: rebasing the layers would lose those fixes.

## 4. Open the drafts

```sh
gh stack init --base main stack/01-issue-… stack/02-issue-… …
gh stack submit --auto
```

`init` adopts the branches in order, bottom first; `submit --auto` pushes them and opens one draft PR per branch,
linked as a Stack on GitHub, the bottom one based on `main`.

## 5. Write each body

For each PR, read its issue (`gh issue view N`) and its own diff (`gh pr diff <pr>`), then write the body with the
`/pr` skill, scoped to that diff alone. Give it a title in the glossary's terms, and end the body with `Closes #N`.

```sh
gh pr edit <pr> --title "<title>" --body-file <file>
```

Note each PR's door (one-way or two-way) from its `/pr` body.

Done when every PR in the stack has a `/pr` body ending `Closes #N` for its own issue, and a door.

## 6. Report

In chat, list the stack bottom-up: PR number, link, issue and door.

When a one-way PR sits below a two-way PR, warn: name both PRs and say the `/pr` rule is two-way before one-way. Change
nothing: don't reorder, rebase or edit the stack. The fix belongs in how the next spec's tickets are cut.

Then tell the owner the next steps are theirs: mark the PRs ready for review, and merge them bottom-up with
`gh stack merge`.
