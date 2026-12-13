// Assembles a whole HTTP/1.1 request from pieces of any size.
//
// Already in the stack, ready to use:
//   parseRequestLine(data), from checkpoint 1: { line, consumed }
//   Headers, from checkpoint 2: parse(data) returns { n, done }; get, set, entries
//   interface HTTPRequest { method; target; version; headers: Headers; body: string }

class RequestParser {
  // Appends data to what has already arrived and advances as far as it can.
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
