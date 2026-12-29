// Uma conexão HTTP/1.1 que atende vários pedidos, um depois do outro, até alguém fechar.
//
// Já existem na pilha, prontos para usar:
//   parseRequestLine(data), de HTTP 1 · Linha de pedido: { line, consumed }
//   Headers, de HTTP 2 · Cabeçalhos: parse(data) devolve { n, done }; get, set, entries
//   RequestParser, de HTTP 3 · Requisição inteira: push(data), done(), request()
//   ResponseWriter e defaultHeaders, de HTTP 4 · Resposta
//   interface HTTPRequest { method; target; version; headers: Headers; body: string }
//   type Handler = (req: HTTPRequest, w: ResponseWriter) => void
//   interface Sink { push(data: string): void; close(): void }   (o ByteStream de saída)

class PersistentConnection {
  constructor(private readonly handler: Handler, private readonly out: Sink) {}

  // Bytes que o TCP entregou: o resto de um pedido, um pedido inteiro ou vários.
  // Responde a cada pedido completo, na ordem, e guarda o que sobrar.
  receive(data: string): void {
    // TODO
  }

  // O cliente fechou o envio. Pedido pela metade: 400. Entre dois pedidos: só fecha.
  end(): void {
    // TODO
  }
}
