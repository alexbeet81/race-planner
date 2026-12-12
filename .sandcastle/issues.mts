import { execFile } from "node:child_process";
import { promisify } from "node:util";

type RawIssue = {
  number: number;
  title: string;
  body: string;
  labels: { name: string }[];
  comments: { body: string }[];
  blockedBy: { nodes: { number: number; state: string }[] };
};

export type Issue = {
  number: number;
  title: string;
  body: string;
  labels: string[];
  comments: string[];
  blockedBy: number[];
};

// An in-stack blocker is still open, but its work is already on the integration branch (#87).
export const toIssues = (raw: RawIssue[], inStack: number[]): Issue[] =>
  raw.map(({ number, title, body, labels, comments, blockedBy }) => ({
    number,
    title,
    body,
    labels: labels.map((l) => l.name),
    comments: comments.map((c) => c.body),
    blockedBy: blockedBy.nodes
      .filter((b) => b.state === "OPEN" && !inStack.includes(b.number))
      .map((b) => b.number),
  }));

// The planner may still pick a blocked issue (e.g. as its fallback), so this is the real check.
export const unblocked = <P extends { id: string }>(plan: P[], issues: Issue[]): P[] =>
  plan.filter((p) => !issues.find((i) => String(i.number) === p.id)?.blockedBy.length);

const ghJson = async (...args: string[]) =>
  JSON.parse((await promisify(execFile)("gh", args, { maxBuffer: 64 * 1024 * 1024 })).stdout);

export const readyIssues = async (): Promise<Issue[]> => {
  const [raw, inStack] = await Promise.all([
    ghJson("issue", "list", "--state", "open", "--label", "ready-for-agent", "--limit", "100",
      "--json", "number,title,body,labels,comments,blockedBy"),
    ghJson("issue", "list", "--state", "open", "--label", "in-stack", "--limit", "100", "--json", "number"),
  ]);
  return toIssues(raw, inStack.map((i: { number: number }) => i.number));
};

// plan-prompt.md runs this file to show the planner the issues.
if (import.meta.url === `file://${process.argv[1]}`) {
  console.log(JSON.stringify(await readyIssues()));
}
