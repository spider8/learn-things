// The headers of an HTTP message: "Host: web\r\n", one per line, up to an empty line.

class Headers {
  // Reads one line from the start of data. No CRLF yet: { n: 0, done: false }.
  // Empty line: { n: 2, done: true }. A field: stores it and returns { n, done: false }.
  parse(data: string): { n: number; done: boolean } {
    return { n: 0, done: false }; // TODO
  }

  // Case-insensitive: get('HOST') finds the host field.
  get(name: string): string | undefined {
    return undefined; // TODO
  }

  // Repeated field: joins it to the old value with ", ".
  set(name: string, value: string): void {
    // TODO
  }

  replace(name: string, value: string): void {
    // TODO
  }

  delete(name: string): void {
    // TODO
  }

  // The [lowercase name, value] pairs, in the order each name appeared.
  entries(): [string, string][] {
    return []; // TODO
  }
}
