type URLRecord = { scheme: string; host: string; port: number | null; path: string[]; query: string | null; fragment: string | null };

const DEFAULT_PORTS: Record<string, number> = { http: 80, https: 443 };

// A character as UTF-8 bytes in %XX form: utf8Percent('é') is '%C3%A9'.
function utf8Percent(c: string): string {
  return Array.from(TextEncoderLite(c)).map(b => '%' + b.toString(16).toUpperCase().padStart(2, '0')).join('');
}

function TextEncoderLite(c: string): number[] {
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
