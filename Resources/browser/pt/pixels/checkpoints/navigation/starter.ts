type URLRecord = { scheme: string; host: string; port: number | null; path: string[]; query: string | null; fragment: string | null };

const DEFAULT_PORTS: Record<string, number> = { http: 80, https: 443 };

// Um caractere como bytes de UTF-8 na forma %XX: utf8Percent('é') é '%C3%A9'.
function utf8Percent(c: string): string {
  return utf8Bytes(c).map(b => '%' + b.toString(16).toUpperCase().padStart(2, '0')).join('');
}

// Os bytes de UTF-8 de um caractere. Um código abaixo de 0x80 (128) é um byte só. Acima disso,
// os bits do código se espalham por dois a quatro bytes, seis bits em cada byte depois do
// primeiro: code >> 6 descarta os seis bits mais baixos, code & 63 guarda só esses seis (63 é
// 111111 em binário), e | liga os bits que marcam os bytes: 0xc0, 0xe0 ou 0xf0 no primeiro,
// 0x80 nos outros.
function utf8Bytes(c: string): number[] {
  const code = c.codePointAt(0)!;
  if (code < 0x80) return [code];
  if (code < 0x800) return [0xc0 | (code >> 6), 0x80 | (code & 63)];
  if (code < 0x10000) return [0xe0 | (code >> 12), 0x80 | ((code >> 6) & 63), 0x80 | (code & 63)];
  return [0xf0 | (code >> 18), 0x80 | ((code >> 12) & 63), 0x80 | ((code >> 6) & 63), 0x80 | (code & 63)];
}

// Um endereço em partes, resolvido contra base quando é relativo, ou null quando não é um.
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
