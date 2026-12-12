import assert from "node:assert/strict";
import { test } from "node:test";
import { toIssues, unblocked } from "./issues.mts";

const raw = (number: number, blockers: { number: number; state: string }[]) => ({
  number,
  title: `Issue ${number}`,
  body: "",
  labels: [{ name: "ready-for-agent" }],
  comments: [{ body: "hi" }],
  blockedBy: { nodes: blockers },
});

test("lists each issue's open blockers, leaving out closed and in-stack ones", () => {
  const [issue] = toIssues(
    [raw(87, [{ number: 84, state: "OPEN" }, { number: 85, state: "OPEN" }, { number: 80, state: "CLOSED" }])],
    [85],
  );
  assert.deepEqual(issue, {
    number: 87,
    title: "Issue 87",
    body: "",
    labels: ["ready-for-agent"],
    comments: ["hi"],
    blockedBy: [84],
  });
});

test("drops planned issues that have open blockers, keeps the rest", () => {
  const issues = toIssues(
    [raw(85, [{ number: 84, state: "OPEN" }]), raw(86, [{ number: 84, state: "OPEN" }]), raw(83, [])],
    [84],
  ).concat(toIssues([raw(88, [{ number: 83, state: "OPEN" }])], []));
  const plan = ["85", "86", "83", "88"].map((id) => ({ id, title: "", branch: `sandcastle/issue-${id}` }));

  assert.deepEqual(unblocked(plan, issues).map((p) => p.id), ["85", "86", "83"]);
});
