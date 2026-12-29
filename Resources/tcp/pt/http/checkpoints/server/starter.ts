// Uma conexão HTTP/1.1 do lado do servidor: lê a requisição, chama o handler e fecha.
//
// Já existem na pilha, prontos para usar:
//   RequestParser, de HTTP 3 · Requisição inteira: push(data), done(), request()
//   ResponseWriter e defaultHeaders, de HTTP 4 · Resposta
//   type Handler = (req: HTTPRequest, w: ResponseWriter) => void
//   interface Sink { push(data: string): void; close(): void }   (o ByteStream de saída)

class HTTPConnection {
  constructor(private readonly handler: Handler, private readonly out: Sink) {}

  // Bytes que o TCP entregou. Requisição pronta: handler, resposta e out.close().
  // Pedido malformado: 400. Handler quebrou antes de escrever: 500.
  receive(data: string): void {
    // TODO
  }

  // O cliente fechou o envio. Pedido pela metade: 400. Nada recebido: só fecha.
  end(): void {
    // TODO
  }
}
