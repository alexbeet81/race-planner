import { setTimeout as sleep } from "node:timers/promises";

// When to retry after Claude's subscription limit, e.g.
// "You've hit your 5-hour limit · resets 3:10am (UTC)".
export const retryAt = (message: string, now: Date): Date | undefined => {
  const match = /resets (\d{1,2})(?::(\d{2}))?(am|pm) \(UTC\)/.exec(message);
  if (!match) {
    if (!/hit your .*limit/.test(message)) return undefined;
    return new Date(now.getTime() + 60 * 60 * 1000);
  }
  const [, hour, minute = "0", half] = match;
  const at = new Date(now);
  at.setUTCHours((Number(hour) % 12) + (half === "pm" ? 12 : 0), Number(minute) + 1, 0, 0);
  if (at <= now) at.setUTCDate(at.getUTCDate() + 1);
  return at;
};

// The agent factory records the ID of each conversation it starts here.
export type Session = { id?: string };

export const RESUME_PROMPT =
  "You were stopped by Claude's usage limit, which has now reset. Carry on from where you left off.";

// What one attempt overrides in the step's run() options.
export type Attempt<A> = {
  agent: A;
  resumeSession?: string;
  prompt?: string;
  promptFile?: undefined;
  promptArgs?: undefined;
  maxIterations?: number;
};

// Runs a step; on the usage limit, waits for the reset and resumes the cut-off
// conversation. Resume is one round (Sandcastle's rule), so a longer step then runs fresh.
export const untilLimitResets = async <A, T extends { completionSignal?: string }>(
  options: {
    agent: (session?: Session) => A;
    maxIterations: number;
    wait?: (ms: number) => Promise<unknown>;
  },
  run: (attempt: Attempt<A>) => Promise<T>,
): Promise<T> => {
  const wait = options.wait ?? sleep;
  const session: Session = {};
  let resumeId: string | undefined;
  for (;;) {
    const resuming = resumeId;
    resumeId = undefined;
    try {
      if (!resuming) return await run({ agent: options.agent(session) });
      const result = await run({
        agent: options.agent(),
        resumeSession: resuming,
        prompt: RESUME_PROMPT,
        promptFile: undefined,
        promptArgs: undefined,
        maxIterations: 1,
      });
      if (options.maxIterations === 1 || result.completionSignal) return result;
    } catch (error) {
      const at = retryAt(String(error), new Date());
      if (!at) {
        if (resuming) continue;
        throw error;
      }
      resumeId = session.id;
      console.log(`Usage limit hit. Waiting until ${at.toISOString()} to retry.`);
      await wait(at.getTime() - Date.now());
    }
  }
};
