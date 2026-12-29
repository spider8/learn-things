// Escreve uma resposta HTTP/1.1 em out: linha de status, cabeçalhos e corpo, nessa ordem.
//
// Já existem na pilha, prontos para usar:
//   Headers, de HTTP 2 · Cabeçalhos: set(nome, valor) e entries()
//   interface Sink { push(data: string): void; close(): void }   (um ByteStream serve)

class ResponseWriter {
  constructor(private readonly out: Sink) {}

  // "HTTP/1.1 200 OK\r\n". Código sem frase conhecida: "HTTP/1.1 418 \r\n".
  writeStatusLine(code: number): void {
    // TODO
  }

  // Uma linha "nome: valor\r\n" por campo, e a linha vazia no fim.
  writeHeaders(headers: Headers): void {
    // TODO
  }

  writeBody(data: string): void {
    // TODO
  }
}

// Content-Length, Connection: close e Content-Type: text/plain, nessa ordem.
function defaultHeaders(contentLength: number): Headers {
  return new Headers(); // TODO
}
