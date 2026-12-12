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
