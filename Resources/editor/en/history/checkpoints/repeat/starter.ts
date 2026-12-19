// Whether . can repeat this command.
function isChange(command: Command): boolean {
  return false;
}

// The keys that repeat the last change, with a new count when one was typed before the dot.
function dotKeys(change: { command: Command; typed: string[] }, count: number | null): string[] {
  return [];
}
