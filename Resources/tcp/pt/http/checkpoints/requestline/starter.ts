// A primeira linha de uma requisição HTTP/1.1: "GET /index.html HTTP/1.1\r\n".
//
// Já existe na pilha, pronta para usar:
//   interface RequestLine { method: string; target: string; version: string }

// Lê a linha do começo de data. Sem CRLF ainda: { line: null, consumed: 0 }.
// Com a linha inteira: os três campos e quantos bytes ela ocupa, contando o CRLF.
// Linha malformada: throw new Error(...).
function parseRequestLine(data: string): { line: RequestLine | null; consumed: number } {
  return { line: null, consumed: 0 }; // TODO
}
