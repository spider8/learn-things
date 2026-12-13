// The first line of an HTTP/1.1 request: "GET /index.html HTTP/1.1\r\n".
//
// Already in the stack, ready to use:
//   interface RequestLine { method: string; target: string; version: string }

// Reads the line from the start of data. No CRLF yet: { line: null, consumed: 0 }.
// With the whole line: the three fields and how many bytes it takes, counting the CRLF.
// Malformed line: throw new Error(...).
function parseRequestLine(data: string): { line: RequestLine | null; consumed: number } {
  return { line: null, consumed: 0 }; // TODO
}
