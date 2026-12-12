// Sandcastle merges into the branch it runs on, so it must never be main (#82).
export const notIntegrationBranch = (branch: string): string | undefined => {
  if (branch.startsWith("integrate/")) return undefined;
  return `Sandcastle runs only on a feature integration branch, but this is ${branch ? `\`${branch}\`` : "a detached HEAD"}. Check out \`integrate/<spec>\` and run it again.`;
};
