// Writes an HTTP/1.1 response to out: status line, headers, and body, in that order.
//
// Already in the stack, ready to use:
//   Headers, from HTTP 2 · Headers: set(name, value) and entries()
//   interface Sink { push(data: string): void; close(): void }   (a ByteStream works)

class ResponseWriter {
  constructor(private readonly out: Sink) {}

  // "HTTP/1.1 200 OK\r\n". Code without a known phrase: "HTTP/1.1 418 \r\n".
  writeStatusLine(code: number): void {
    // TODO
  }

  // One "name: value\r\n" line per field, and the empty line at the end.
  writeHeaders(headers: Headers): void {
    // TODO
  }

  writeBody(data: string): void {
    // TODO
  }
}

// Content-Length, Connection: close, and Content-Type: text/plain, in that order.
function defaultHeaders(contentLength: number): Headers {
  return new Headers(); // TODO
}
