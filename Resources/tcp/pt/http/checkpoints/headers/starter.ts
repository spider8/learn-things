// Os cabeçalhos de uma mensagem HTTP: "Host: web\r\n", um por linha, até uma linha vazia.

class Headers {
  // Lê uma linha do começo de data. Sem CRLF ainda: { n: 0, done: false }.
  // Linha vazia: { n: 2, done: true }. Um campo: guarda e devolve { n, done: false }.
  parse(data: string): { n: number; done: boolean } {
    return { n: 0, done: false }; // TODO
  }

  // Sem diferenciar maiúsculas: get('HOST') acha o campo host.
  get(name: string): string | undefined {
    return undefined; // TODO
  }

  // Campo repetido: junta ao valor antigo com ", ".
  set(name: string, value: string): void {
    // TODO
  }

  replace(name: string, value: string): void {
    // TODO
  }

  delete(name: string): void {
    // TODO
  }

  // Os pares [nome em minúsculas, valor], na ordem em que cada nome apareceu.
  entries(): [string, string][] {
    return []; // TODO
  }
}
