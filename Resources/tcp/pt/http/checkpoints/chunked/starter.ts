// Um corpo com Transfer-Encoding: chunked, escrito em pedaços por um ResponseWriter.
//
// Já existe na pilha, pronto para usar:
//   ResponseWriter, de HTTP 4 · Resposta, já depois dos cabeçalhos: writeBody(data)
//   Headers, de HTTP 2 · Cabeçalhos: entries()

class ChunkedBody {
  constructor(private readonly writer: ResponseWriter) {}

  // "<tamanho em hexadecimal>\r\n<data>\r\n". data vazio: não escreve nada.
  write(data: string): void {
    // TODO
  }

  // "0\r\n", um "nome: valor\r\n" por trailer, e "\r\n".
  end(trailers?: Headers): void {
    // TODO
  }
}
