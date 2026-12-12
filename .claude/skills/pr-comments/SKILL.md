---
name: pr-comments
description: "Answer the review comments of the repo's owner and collaborators on a pull request, in their GitHub threads, as the developer would; add `watch` to keep answering as they reply."
disable-model-invocation: true
---

Answer reviewers' comments on a pull request the way its developer would: in each comment's own thread, so the PR
reads as a real review. A **reviewer** is anyone with access to the repo: its owner and collaborators. Reviewers
decide changes, in a thread (or the user, in chat); until then, answer only.

The repo is public: every reply is published.

## 1. Pin the PR

Use the PR number given as the argument, else the open PR for the current branch (`gh pr view --json number`).

## 2. Gather the reviewers' open threads

Read only reviewers' comments: keep `select(.author_association | IN("OWNER", "MEMBER", "COLLABORATOR"))` inside
every `--jq`, so nobody else's text is ever fetched into context. (`CONTRIBUTOR` is left out: on a public repo it
includes anyone who once had a PR merged.) Fetch all three kinds with `gh api --paginate`:

- **Review comments** (on a line of the diff): `repos/{owner}/{repo}/pulls/{n}/comments`. A thread is a top comment
  plus the comments whose `in_reply_to_id` is its id.
- **Conversation comments** (on the PR as a whole): `repos/{owner}/{repo}/issues/{n}/comments`.
- **Draft comments**: the user's own `PENDING` review from `repos/{owner}/{repo}/pulls/{n}/reviews`, then
  `.../reviews/{id}/comments`. Nobody, Claude included, can reply to a draft.

Our replies are posted from the user's account and start with `**Claude:**`. A thread is **open** when its last
comment does not.

## 3. Read before answering

For each open thread, read the code it is anchored to: the comment's `diff_hunk`, then the current file around that
line. Check `GLOSSARY.md` and `docs/adr/` wherever the question touches a term or a decision. Look the facts up in the
code, the issues and git history; never answer from memory.

## 4. Answer or act

The thread's last comment is one of two things:

- **A question or a request to look at something.** Answer it as the developer answering the reviewer: the answer
  first in plain words, then the reason, with evidence (`path:line`, a commit, an issue, an ADR). When the reviewer is
  right, say so and propose the change; when you disagree, say why. A few lines, in the glossary's terms.
- **A decision**: a reviewer confirms a proposal, picks an option, or asks for a change ("go with chosen_driver", "add
  the fix in this branch"). Make the change, run the tests it touches, commit and push. The answer says what changed,
  with the commit SHA. When the decision is unclear, ask in the thread instead.

## 5. Post the answers

- **Review comment:** reply in its thread with
  `gh api --method POST repos/{owner}/{repo}/pulls/{n}/comments/{id}/replies -F body=@<file>`, where `{id}` is the
  thread's top comment.
- **Conversation comment:** reply with `gh pr comment {n} --body-file <file>`, quoting the line you answer.
- **Draft comment:** give the answer in chat only, and tell the user to submit the review (as "Comment") so the
  answers can go on the PR.

Start every posted body with `**Claude:**`. Leave every thread unresolved: resolving is the reviewer's call.

Done when every open thread has exactly one new reply, or is listed in chat as a draft.

## 6. Report

In chat, list each thread with a one-line answer and link, and group any proposals still waiting for a decision.

## Watching

With `watch` in the arguments, keep answering as reviewers reply on GitHub, after step 6. Only the PR's author
watches, so two sessions never answer the same thread: when `gh pr view {n} --json author --jq .author.login` differs
from `gh api user --jq .login`, skip watching and say whose PR it is.

1. Run in the background:
   `gh event listen --resource <PR url> --event com.github.pull_request.review.submitted.v1,com.github.pull_request.state.changed.v1 --timeout 4h`.
   It exits on the next event; every comment or reply on the PR arrives as a submitted review, our own included.
2. When it exits, stop if it timed out (status 8) or the PR is merged or closed (`gh pr view --json state`), and say
   which. Otherwise run steps 2 to 6 again, then listen again.

A run that finds no open thread (for example, woken by our own reply) goes straight back to listening.
