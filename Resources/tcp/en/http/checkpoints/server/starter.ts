// A server-side HTTP/1.1 connection: reads the request, calls the handler, and closes.
//
// Already in the stack, ready to use:
//   RequestParser, from HTTP 3 · Whole request: push(data), done(), request()
//   ResponseWriter and defaultHeaders, from HTTP 4 · Response
//   type Handler = (req: HTTPRequest, w: ResponseWriter) => void
//   interface Sink { push(data: string): void; close(): void }   (the outbound ByteStream)

class HTTPConnection {
  constructor(private readonly handler: Handler, private readonly out: Sink) {}

  // Bytes that TCP delivered. Request done: handler, response, and out.close().
  // Malformed request: 400. Handler broke before writing: 500.
  receive(data: string): void {
    // TODO
  }

  // The client closed its sending side. Half a request: 400. Nothing received: just close.
  end(): void {
    // TODO
  }
}
