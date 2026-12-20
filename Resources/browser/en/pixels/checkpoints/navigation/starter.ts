type URLRecord = { scheme: string; host: string; port: number | null; path: string[]; query: string | null; fragment: string | null };

const DEFAULT_PORTS: Record<string, number> = { http: 80, https: 443 };

// A character as UTF-8 bytes in %XX form: utf8Percent('é') is '%C3%A9'.
function utf8Percent(c: string): string {
  return utf8Bytes(c).map(b => '%' + b.toString(16).toUpperCase().padStart(2, '0')).join('');
}

// The UTF-8 bytes of one character. A code below 0x80 (128) is one byte. Above that, the bits
// of the code are spread over two to four bytes, six bits in each byte after the first:
// code >> 6 drops the six lowest bits, code & 63 keeps only those six (63 is 111111 in binary),
// and | sets the bits that mark the bytes: 0xc0, 0xe0 or 0xf0 on the first, 0x80 on the others.
function utf8Bytes(c: string): number[] {
  const code = c.codePointAt(0)!;
  if (code < 0x80) return [code];
  if (code < 0x800) return [0xc0 | (code >> 6), 0x80 | (code & 63)];
  if (code < 0x10000) return [0xe0 | (code >> 12), 0x80 | ((code >> 6) & 63), 0x80 | (code & 63)];
  return [0xf0 | (code >> 18), 0x80 | ((code >> 12) & 63), 0x80 | ((code >> 6) & 63), 0x80 | (code & 63)];
}

// An address in parts, resolved against base when it is relative, or null when it is not one.
function parseURL(input: string, base: URLRecord | null = null): URLRecord | null {
  return null;
}

function serializeURL(url: URLRecord): string {
  return '';
}

class History {
  entries: string[] = [];
  index = -1;

  visit(url: string): void {}

  get current(): string | null {
    return null;
  }

  back(): string | null {
    return null;
  }

  forward(): string | null {
    return null;
  }

  get canGoBack(): boolean {
    return false;
  }

  get canGoForward(): boolean {
    return false;
  }
}
