---
name: pr-comments
description: "Answer the review comments on a pull request in their GitHub threads, as the developer would."
disable-model-invocation: true
---

Answer a reviewer's comments on a pull request the way its developer would: in each comment's own thread, so the
PR reads as a real review. Answers only: change no code until the user decides, in a later turn.

The repo is public: every reply is published.

## 1. Pin the PR

Use the PR number given as the argument, else the open PR for the current branch (`gh pr view --json number`).

## 2. Gather the open threads

Fetch all three kinds, with `gh api --paginate`:

- **Review comments** (on a line of the diff): `repos/{owner}/{repo}/pulls/{n}/comments`. A thread is a top comment
  plus the comments whose `in_reply_to_id` is its id.
- **Conversation comments** (on the PR as a whole): `repos/{owner}/{repo}/issues/{n}/comments`.
- **Draft comments**: the user's own `PENDING` review from `repos/{owner}/{repo}/pulls/{n}/reviews`, then
  `.../reviews/{id}/comments`. Nobody, Claude included, can reply to a draft.

A thread is **open** when its last comment is not one of our replies (they start with `**Claude:**`).

## 3. Read before answering

For each open thread, read the code it is anchored to: the comment's `diff_hunk`, then the current file around that
line. Check `GLOSSARY.md` and `docs/adr/` wherever the question touches a term or a decision. Look the facts up in the
code, the issues and git history; never answer from memory.

## 4. Write each answer

One answer per open thread, as the developer answering the reviewer:

- Answer the question first, in plain words, then give the reason.
- Point at the evidence: `path:line`, a commit, an issue, an ADR.
- When the reviewer is right, say so and propose the change. When you disagree, say why. Either way the user decides.
- Keep it to a few lines. Use the glossary's terms.

## 5. Post the answers

- **Review comment:** reply in its thread with
  `gh api --method POST repos/{owner}/{repo}/pulls/{n}/comments/{id}/replies -f body=...`.
- **Conversation comment:** reply with `gh pr comment {n} --body ...`, quoting the line you answer.
- **Draft comment:** give the answer in chat only, and tell the user to submit the review (as "Comment") so the
  answers can go on the PR.

Start every posted body with `**Claude:**`, so the thread shows who answered, and so a later run can tell answered
threads from open ones. Leave every thread unresolved: resolving is the reviewer's call.

Done when every open thread has exactly one reply, or is listed in chat as a draft.

## 6. Report

In chat, list each thread with a one-line answer and link, and group the proposed changes so the user can decide them
in one message.

## When the user decides

Make the agreed changes and commit them. Then reply in each affected thread with what changed and the commit SHA,
again starting with `**Claude:**`.
