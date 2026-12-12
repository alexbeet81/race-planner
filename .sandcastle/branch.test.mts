import assert from "node:assert/strict";
import { test } from "node:test";
import { notIntegrationBranch } from "./branch.mts";

test("refuses main, naming it and the integrate/<spec> convention", () => {
  const message = notIntegrationBranch("main");
  assert.match(message ?? "", /`main`/);
  assert.match(message ?? "", /integrate\/<spec>/);
});

test("refuses any branch not under integrate/, and a detached HEAD", () => {
  assert.ok(notIntegrationBranch("sandcastle/issue-83"));
  assert.ok(notIntegrationBranch("my-integrate/x"));
  assert.match(notIntegrationBranch("") ?? "", /detached HEAD/);
});

test("runs on an integration branch", () => {
  assert.equal(notIntegrationBranch("integrate/spec-42"), undefined);
});
