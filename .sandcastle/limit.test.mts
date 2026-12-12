import assert from "node:assert/strict";
import { test } from "node:test";
import { RESUME_PROMPT, retryAt, untilLimitResets, type Session } from "./limit.mts";

const now = new Date("2026-12-12T00:24:06Z");
const limit = new Error("AgentError: claude-code exited with code 1:\nYou've hit your 5-hour limit · resets 3:10am (UTC)");
// Stands in for claudeCode: a tracked session gets an ID, as --session-id would give it.
const agent = (session?: Session) => {
  if (session) session.id = "cut-off-session";
  return "agent";
};
const noWait = async () => {};

test("after the limit resets, resumes the cut-off conversation", async () => {
  const attempts: unknown[] = [];
  const result = await untilLimitResets({ agent, maxIterations: 1, wait: noWait }, async (attempt) => {
    attempts.push(attempt);
    if (attempts.length === 1) throw limit;
    return { completionSignal: "<promise>COMPLETE</promise>" };
  });

  assert.deepEqual(result, { completionSignal: "<promise>COMPLETE</promise>" });
  assert.deepEqual(attempts[1], {
    agent: "agent",
    resumeSession: "cut-off-session",
    prompt: RESUME_PROMPT,
    promptFile: undefined,
    promptArgs: undefined,
    maxIterations: 1,
  });
});

test("a longer step carries on fresh if the resumed round didn't finish", async () => {
  const attempts: { resumeSession?: string }[] = [];
  await untilLimitResets({ agent, maxIterations: 100, wait: noWait }, async (attempt) => {
    attempts.push(attempt);
    if (attempts.length === 1) throw limit;
    return { completionSignal: attempts.length === 3 ? "done" : undefined };
  });

  assert.deepEqual(
    attempts.map((a) => a.resumeSession),
    [undefined, "cut-off-session", undefined],
  );
});

test("starts fresh when the resume itself fails", async () => {
  const attempts: { resumeSession?: string }[] = [];
  await untilLimitResets({ agent, maxIterations: 1, wait: noWait }, async (attempt) => {
    attempts.push(attempt);
    if (attempts.length === 1) throw limit;
    if (attempts.length === 2) throw new Error('resumeSession "cut-off-session" not found');
    return {};
  });

  assert.deepEqual(
    attempts.map((a) => a.resumeSession),
    [undefined, "cut-off-session", undefined],
  );
});

test("any other error still stops the step", async () => {
  await assert.rejects(
    untilLimitResets({ agent, maxIterations: 1, wait: noWait }, async () => {
      throw new Error("claude-code exited with code 1: ENOENT");
    }),
    /ENOENT/,
  );
});

test("waits until a minute after the reset time", () => {
  assert.deepEqual(
    retryAt("You've hit your 5-hour limit · resets 3:10am (UTC)", now),
    new Date("2026-12-12T03:11:00Z"),
  );
});

test("a reset time already past today means tomorrow", () => {
  assert.deepEqual(
    retryAt(
      "You've hit your 5-hour limit · resets 2am (UTC)",
      new Date("2026-12-12T22:30:00Z"),
    ),
    new Date("2026-12-13T02:01:00Z"),
  );
});

test("reads pm and 12am times", () => {
  assert.deepEqual(
    retryAt("You've hit your 5-hour limit · resets 4:30pm (UTC)", now),
    new Date("2026-12-12T16:31:00Z"),
  );
  assert.deepEqual(
    retryAt("You've hit your 5-hour limit · resets 12am (UTC)", now),
    new Date("2026-12-13T00:01:00Z"),
  );
});

test("a limit with a reset time it can't read waits an hour", () => {
  assert.deepEqual(
    retryAt("You've hit your weekly limit · resets Dec 15, 9am (Europe/London)", now),
    new Date("2026-12-12T01:24:06Z"),
  );
});

test("any other error is not a limit", () => {
  assert.equal(retryAt("claude-code exited with code 1: ENOENT", now), undefined);
});
