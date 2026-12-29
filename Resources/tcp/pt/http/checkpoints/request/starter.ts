// Junta uma requisição HTTP/1.1 inteira a partir de pedaços de qualquer tamanho.
//
// Já existem na pilha, prontos para usar:
//   parseRequestLine(data), de HTTP 1 · Linha de pedido: { line, consumed }
//   Headers, de HTTP 2 · Cabeçalhos: parse(data) devolve { n, done }; get, set, entries
//   interface HTTPRequest { method; target; version; headers: Headers; body: string }

class RequestParser {
  // Acrescenta data ao que já chegou e avança o quanto der.
  push(data: string): void {
    // TODO
  }

  done(): boolean {
    return false; // TODO
  }

  request(): HTTPRequest {
    return { method: '', target: '', version: '', headers: new Headers(), body: '' }; // TODO
  }
}
