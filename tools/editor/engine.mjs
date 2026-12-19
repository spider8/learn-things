// O motor do editor no Node: os mesmos kernel.ts, pieces.ts e reference.ts do app, sem os tipos.
// Os outros scripts de tools/editor carregam o motor por aqui.

import { readFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import vm from 'node:vm';

export const root = join(dirname(fileURLToPath(import.meta.url)), '../../Resources/editor');
export const read = (...p) => readFileSync(join(root, ...p), 'utf8');

const compiler = vm.createContext({});
vm.runInContext('var self = this;', compiler);
vm.runInContext(read('../shared/js/sucrase.js'), compiler);
export const strip = code => compiler.__tsStrip(code);

/* Um contexto com o motor carregado. `extra` são scripts a mais, já sem tipos. */
export function engine(extra = []) {
  const ctx = vm.createContext({});
  for (const file of ['kernel.ts', 'pieces.ts', 'reference.ts']) {
    vm.runInContext(strip(read('js', file)), ctx, { filename: file });
  }
  for (const [name, js] of extra) vm.runInContext(js, ctx, { filename: name });
  vm.runInContext('var __api = { Editor, Doc, Walker };', ctx);
  return ctx;
}

/* Roda um caso na referência: o texto em linhas, o cursor e as teclas na notação do Vim. */
export function runCase(ctx, c) {
  ctx.__case = c;
  return vm.runInContext(`(() => {
    const c = __case;
    const ed = new __api.Editor(c.lines.join('\\n') + '\\n', __reference, c.buffer ?? 'pieces');
    ed.cursor = { row: c.row, col: c.col };
    ed.want = c.col;
    ed.send(c.keys);
    return {
      lines: ed.lines(), row: ed.cursor.row, col: ed.cursor.col,
      reg: ed.register ? ed.register.text : '', linewise: ed.register ? ed.register.linewise : false,
      mode: ed.mode,
    };
  })()`, ctx, { timeout: 2000 });
}

/* As teclas cortadas em comandos completos, como o editor de referência os lê: o Vim recebe um
   :normal por comando. */
export function chunks(ctx, c) {
  ctx.__case = c;
  return vm.runInContext(`(() => {
    const ed = new __api.Editor(__case.lines.join('\\n') + '\\n', __reference);
    ed.cursor = { row: __case.row, col: __case.col };
    const out = [];
    let current = '';
    for (const k of __reference.parseKeys(__case.keys)) {
      // Um ponto sem mudança antes repetiria no Vim a mudança do caso anterior: o caso não serve.
      if (k === '.' && ed.mode === 'normal' && !ed.lastChange) return null;
      current += k === '<' ? '<lt>' : k;
      ed.key(k);
      if (ed.mode === 'normal' && ed.pending.length === 0) {
        out.push(current);
        current = '';
      }
    }
    if (current) out.push(current);
    return out;
  })()`, ctx, { timeout: 2000 });
}
