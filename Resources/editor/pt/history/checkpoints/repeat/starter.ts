// Se o . pode repetir este comando.
function isChange(command: Command): boolean {
  return false;
}

// As teclas que repetem a última mudança, com uma contagem nova quando uma foi digitada antes do ponto.
function dotKeys(change: { command: Command; typed: string[] }, count: number | null): string[] {
  return [];
}
