// Carrega o motor de referência do navegador no Node, como o app carrega no JavaScriptCore:
// fonts.ts, kernel.ts, pieces.ts e reference.ts, sem os tipos.
import { readFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import vm from 'node:vm';

export const root = join(dirname(fileURLToPath(import.meta.url)), '../../Resources/browser');
export const read = (...p) => readFileSync(join(root, ...p), 'utf8');

const compiler = vm.createContext({});
vm.runInContext('var self = this;', compiler);
vm.runInContext(read('../shared/js/sucrase.js'), compiler);
export const strip = code => compiler.__tsStrip(code);

export const ENGINE = ['fonts.ts', 'kernel.ts', 'pieces.ts', 'reference.ts'];

export function engine() {
  const ctx = vm.createContext({});
  for (const f of ENGINE) vm.runInContext(strip(read('js', f)), ctx, { filename: f });
  return ctx;
}
