// en: Whether . can repeat this command.
// pt: Se o . pode repetir este comando.
function isChange(command: Command): boolean {
  return false;
}

// en: The keys that repeat the last change, with a new count when one was typed before the dot.
// pt: As teclas que repetem a última mudança, com uma contagem nova quando uma foi digitada antes do ponto.
function dotKeys(change: { command: Command; typed: string[] }, count: number | null): string[] {
  return [];
}
