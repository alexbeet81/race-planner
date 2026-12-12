import assert from "node:assert/strict";
import { test } from "node:test";
import { retryAt } from "./limit.mts";

const now = new Date("2026-12-12T00:24:06Z");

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
