// A body with Transfer-Encoding: chunked, written in chunks through a ResponseWriter.
//
// Already in the stack, ready to use:
//   ResponseWriter, from HTTP 4 · Response, already past the headers: writeBody(data)
//   Headers, from HTTP 2 · Headers: entries()

class ChunkedBody {
  constructor(private readonly writer: ResponseWriter) {}

  // "<size in hexadecimal>\r\n<data>\r\n". Empty data: writes nothing.
  write(data: string): void {
    // TODO
  }

  // "0\r\n", one "name: value\r\n" per trailer, and "\r\n".
  end(trailers?: Headers): void {
    // TODO
  }
}
