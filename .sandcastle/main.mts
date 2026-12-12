// Parallel Planner with Review — four-phase orchestration loop
//
// This template drives a multi-phase workflow:
//   Phase 1 (Plan):             An opus agent analyzes open issues, builds a
//                               dependency graph, and outputs a <plan> JSON
//                               listing unblocked issues with branch names.
//   Phase 2 (Execute + Review): For each issue, a sandbox is created via
//                               createSandbox(). The implementer runs first
//                               (100 iterations). If the branch is then ahead
//                               of the current branch, a reviewer runs in the
//                               same sandbox on the same branch (1 iteration).
//                               All issue pipelines run concurrently via
//                               Promise.allSettled().
//   Phase 3 (Merge):            A single agent merges all completed branches
//                               into the current branch.
//
// The outer loop repeats up to MAX_ITERATIONS times so that newly unblocked
// issues are picked up after each round of merges.
//
// Usage:
//   npx tsx .sandcastle/main.mts
// Or add to package.json:
//   "scripts": { "sandcastle": "npx tsx .sandcastle/main.mts" }

import { execFile, spawn } from "node:child_process";
import { randomUUID } from "node:crypto";
import { once } from "node:events";
import { homedir } from "node:os";
import { join } from "node:path";
import { promisify } from "node:util";
import * as sandcastle from "@ai-hero/sandcastle";
import { noSandbox } from "@ai-hero/sandcastle/sandboxes/no-sandbox";
import { z } from "zod";
import { notIntegrationBranch } from "./branch.mts";
import { readyIssues, unblocked } from "./issues.mts";
import { type Session, untilLimitResets } from "./limit.mts";

// The planner emits its plan as JSON inside <plan> tags; Output.object extracts
// and validates it against this schema. We use Zod here, but any Standard
// Schema validator works just as well — Valibot, ArkType, etc. See
// https://standardschema.dev.
const planSchema = z.object({
  issues: z.array(
    z.object({ id: z.string(), title: z.string(), branch: z.string() }),
  ),
});

// True when `branch` has commits the current branch doesn't. The review and
// merge phases ask git rather than trusting this cycle's `commits`: a branch
// an earlier cycle advanced but never merged gets no new commits when its
// issue comes round again, so gating on `commits.length` would skip its
// review and strand it forever.
const isAheadOfHead = async (branch: string): Promise<boolean> => {
  const git = spawn("git", ["rev-list", "--count", `HEAD..${branch}`], {
    stdio: ["ignore", "pipe", "inherit"],
  });
  const closed = once(git, "close");
  let count = "";
  for await (const chunk of git.stdout) {
    count += String(chunk);
  }
  await closed;
  return git.exitCode === 0 && Number(count.trim()) > 0;
};

// GitHub progress is best effort: a failed gh call is logged, not fatal.
const gh = async (...args: string[]): Promise<void> => {
  await promisify(execFile)("gh", args).catch((error: unknown) => {
    console.error(`  gh ${args.join(" ")} failed: ${error}`);
  });
};

// The planner lists only ready-for-agent issues, so in-progress hides an issue
// from any other Sandcastle run.
const claim = (id: string) =>
  gh("issue", "edit", id, "--remove-label", "ready-for-agent", "--add-label", "in-progress");
const release = (id: string) =>
  gh("issue", "edit", id, "--remove-label", "in-progress", "--add-label", "ready-for-agent");
const comment = (id: string, body: string) =>
  gh("issue", "comment", id, "--body", body);
// Merged issues stay open until their stacked PR (with `Closes #N`) reaches main.
const stack = (id: string) =>
  gh("issue", "edit", id, "--remove-label", "in-progress", "--add-label", "in-stack");

// The branch Sandcastle merges into, named in each merged issue's comment.
const integrationBranch = (
  await promisify(execFile)("git", ["branch", "--show-current"])
).stdout.trim();

// ---------------------------------------------------------------------------
// Configuration
// ---------------------------------------------------------------------------

// Maximum number of plan→execute→merge cycles before stopping.
// Raise this if your backlog is large; lower it for a quick smoke-test run.
const MAX_ITERATIONS = 10;

// Agents run straight in the dev container (noSandbox), which is the isolation
// boundary. noSandbox drops Sandcastle's --dangerously-skip-permissions, and a
// headless run can't answer prompts, so bypass them explicitly.
const agent = (session?: Session) =>
  sandcastle.claudeCode("claude-opus-5-5", {
    permissionMode: "bypassPermissions",
    // We pick each conversation's ID so a run cut off by the limit can be resumed:
    // Sandcastle 0.19 drops the ID when a run fails (mattpocock/sandcastle#1055).
    extraArgs: () => {
      if (!session) return [];
      session.id = randomUUID();
      return ["--session-id", session.id];
    },
    // Resume reads the conversation from where Claude saved it, which follows CLAUDE_CONFIG_DIR.
    sessionStorage: {
      hostProjectsDir: join(process.env.CLAUDE_CONFIG_DIR ?? join(homedir(), ".claude"), "projects"),
    },
  });

// Install hooks only for worktree phases (execute + review). Planner and
// merger bind-mount the real checkout (no branch), so an install
// there would rewrite the host's node_modules — e.g. Linux native binaries
// on macOS, or packages removed from the host tree.
const installHooks = {
  sandbox: { onSandboxReady: [{ command: "npm install" }] },
};

// Copy node_modules from the host into the worktree before each execute
// sandbox starts. Avoids a full install from scratch; the hook above
// handles platform-specific binaries and any packages added since the last
// copy. Safe only with a worktree — never pair this with a head bind-mount.
const copyToWorktree = ["node_modules"];

// ---------------------------------------------------------------------------
// Main loop
// ---------------------------------------------------------------------------

const { stdout: currentBranch } = await promisify(execFile)("git", ["branch", "--show-current"]);
const refusal = notIntegrationBranch(currentBranch.trim());
if (refusal) {
  console.error(refusal);
  process.exit(1);
}

for (let iteration = 1; iteration <= MAX_ITERATIONS; iteration++) {
  console.log(`\n=== Iteration ${iteration}/${MAX_ITERATIONS} ===\n`);

  // -------------------------------------------------------------------------
  // Phase 1: Plan
  //
  // The planning agent (opus, for deeper reasoning) reads the open issue list,
  // builds a dependency graph, and selects the issues that can be worked in
  // parallel right now (i.e., no blocking dependencies on other open issues).
  //
  // It outputs a <plan> JSON block — Output.object parses and validates it.
  // -------------------------------------------------------------------------
  // The planner starts over rather than resuming: planning is quick.
  const plan = await untilLimitResets({ agent, maxIterations: 1 }, ({ agent }) => sandcastle.run({
    sandbox: noSandbox(),
    name: "planner",
    // One iteration is enough: the planner just needs to read and reason,
    // not write code. (Structured output requires maxIterations: 1.)
    maxIterations: 1,
    // Opus for planning: dependency analysis benefits from deeper reasoning.
    agent,
    promptFile: "./.sandcastle/plan-prompt.md",
    // Extract and validate the <plan> JSON into a typed object. Throws
    // StructuredOutputError if the tag is missing, the JSON is malformed, or
    // validation fails — which aborts the loop.
    output: sandcastle.Output.object({ tag: "plan", schema: planSchema }),
  }));

  const issues = unblocked(plan.output.issues, await readyIssues());
  for (const dropped of plan.output.issues.filter((i) => !issues.includes(i))) {
    console.log(`  Skipping ${dropped.id}: it has open blockers on GitHub.`);
  }

  if (issues.length === 0) {
    // No unblocked work — either everything is done or everything is blocked.
    console.log("No unblocked issues to work on. Exiting.");
    break;
  }

  console.log(
    `Planning complete. ${issues.length} issue(s) to work in parallel:`,
  );
  for (const issue of issues) {
    console.log(`  ${issue.id}: ${issue.title} → ${issue.branch}`);
  }

  await Promise.all(
    issues.map(async (issue) => {
      await claim(issue.id);
      await comment(issue.id, `Sandcastle started work on branch \`${issue.branch}\`.`);
    }),
  );

  // -------------------------------------------------------------------------
  // Phase 2: Execute + Review
  //
  // For each issue, create a sandbox via createSandbox() so the implementer
  // and reviewer share the same sandbox instance per branch. The implementer
  // runs first; if the branch is ahead of the current branch, the reviewer
  // runs in the same sandbox.
  //
  // Promise.allSettled means one failing pipeline doesn't cancel the others.
  // -------------------------------------------------------------------------

  const settled = await Promise.allSettled(
    issues.map(async (issue) => {
      const sandbox = await sandcastle.createSandbox({
        branch: issue.branch,
        sandbox: noSandbox(),
        hooks: installHooks,
        copyToWorktree,
      });

      try {
        // Run the implementer
        const implement = await untilLimitResets({ agent, maxIterations: 100 }, (attempt) => sandbox.run({
          name: "implementer",
          maxIterations: 100,
          promptFile: "./.sandcastle/implement-prompt.md",
          promptArgs: {
            TASK_ID: issue.id,
            ISSUE_TITLE: issue.title,
            BRANCH: issue.branch,
          },
          ...attempt,
        }));

        // Review whenever the branch has work the current branch lacks, not
        // only when this run committed. An earlier cycle may have committed
        // and then failed before or during its review; the merge phase picks
        // that branch up (see isAheadOfHead), so it must be reviewed here first.
        if (await isAheadOfHead(issue.branch)) {
          const review = await untilLimitResets({ agent, maxIterations: 1 }, (attempt) => sandbox.run({
            name: "reviewer",
            maxIterations: 1,
            promptFile: "./.sandcastle/review-prompt.md",
            promptArgs: {
              BRANCH: issue.branch,
            },
            ...attempt,
          }));
          await comment(
            issue.id,
            `Sandcastle implemented and reviewed this on \`${issue.branch}\`. Waiting to merge.`,
          );

          // Merge commits from both runs so the merge phase sees all of them.
          // Each sandbox.run() only returns commits from its own run.
          return {
            ...review,
            commits: [...implement.commits, ...review.commits],
          };
        }

        return implement;
      } finally {
        await sandbox.close();
      }
    }),
  );

  // Log any agents that threw (network error, sandbox crash, etc.), and
  // only pass branches that are ahead of the current branch to the merge
  // phase, whichever cycle made their commits (see isAheadOfHead). Each one
  // was reviewed in this cycle's Phase 2.
  const finishedIssues: typeof issues = [];
  for (const [i, issue] of issues.entries()) {
    const outcome = settled[i];
    if (outcome?.status === "rejected") {
      console.error(
        `  ✗ ${issue.id} (${issue.branch}) failed: ${outcome.reason}`,
      );
      await comment(issue.id, `Sandcastle stopped without finishing: ${String(outcome.reason).slice(0, 500)}`);
      await release(issue.id);
    } else if (outcome?.status === "fulfilled") {
      finishedIssues.push(issue);
    }
  }
  const ahead = await Promise.all(
    finishedIssues.map(async (issue) => isAheadOfHead(issue.branch)),
  );
  const completedIssues = finishedIssues.filter((_, i) => ahead[i] === true);

  // Not handed back: re-planning it would just repeat the same empty run (see #60).
  await Promise.all(
    finishedIssues
      .filter((issue) => !completedIssues.includes(issue))
      .map((issue) =>
        comment(issue.id, "Sandcastle finished without new commits. A human should check whether this is already done."),
      ),
  );

  const completedBranches = completedIssues.map((i) => i.branch);

  console.log(
    `\nExecution complete. ${completedBranches.length} branch(es) ahead of HEAD:`,
  );
  for (const branch of completedBranches) {
    console.log(`  ${branch}`);
  }

  if (completedBranches.length === 0) {
    // No branch has work the current branch lacks — nothing to merge.
    console.log("No branches ahead of HEAD. Nothing to merge.");
    continue;
  }

  // -------------------------------------------------------------------------
  // Phase 3: Merge
  //
  // One agent merges the completed branches into the current branch, one
  // --no-ff merge each in plan order, so each issue becomes one stacked PR.
  // -------------------------------------------------------------------------
  await untilLimitResets({ agent, maxIterations: 1 }, (attempt) => sandcastle.run({
    sandbox: noSandbox(),
    name: "merger",
    maxIterations: 1,
    promptFile: "./.sandcastle/merge-prompt.md",
    promptArgs: {
      // A markdown list of branch names, one per line.
      BRANCHES: completedBranches.map((b) => `- ${b}`).join("\n"),
    },
    ...attempt,
  }));

  // A branch still ahead of HEAD wasn't merged (e.g. a conflict): free its issue.
  await Promise.all(
    completedIssues.map(async (issue) => {
      if (await isAheadOfHead(issue.branch)) {
        await comment(issue.id, `Sandcastle could not merge \`${issue.branch}\`. It will try again.`);
        await release(issue.id);
      } else {
        await comment(
          issue.id,
          `Sandcastle merged \`${issue.branch}\` into \`${integrationBranch}\`. This stays open until its stacked PR reaches main.`,
        );
        await stack(issue.id);
      }
    }),
  );

  console.log("\nBranches merged.");
}

console.log("\nAll done.");
