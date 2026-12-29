// An HTTP/1.1 connection that serves several requests, one after the other, until someone closes.
//
// Already in the stack, ready to use:
//   parseRequestLine(data), from HTTP 1 · Request line: { line, consumed }
//   Headers, from HTTP 2 · Headers: parse(data) returns { n, done }; get, set, entries
//   RequestParser, from HTTP 3 · Whole request: push(data), done(), request()
//   ResponseWriter and defaultHeaders, from HTTP 4 · Response
//   interface HTTPRequest { method; target; version; headers: Headers; body: string }
//   type Handler = (req: HTTPRequest, w: ResponseWriter) => void
//   interface Sink { push(data: string): void; close(): void }   (the outbound ByteStream)

class PersistentConnection {
  constructor(private readonly handler: Handler, private readonly out: Sink) {}

  // Bytes that TCP delivered: the rest of a request, a whole one, or several.
  // Answers each complete request, in order, and keeps what is left over.
  receive(data: string): void {
    // TODO
  }

  // The client closed its sending side. Half a request: 400. Between requests: just close.
  end(): void {
    // TODO
  }
}
