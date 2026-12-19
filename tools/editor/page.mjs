// Monta a página do Editor de bolso com as peças de referência, como o app monta, e grava num
// arquivo para abrir num navegador: node tools/editor/page.mjs [saida.html] [en|pt]

import { writeFileSync } from 'node:fs';
import { read, strip } from './engine.mjs';

const out = process.argv[2] ?? 'build/editor.html';
const lang = process.argv[3] ?? 'pt';
const sample = 'cor = "verde"\nfunction soma(a, b) {\n\treturn a + b;\n}\n\nUm editor de bolso.\n';
const script = ['kernel.ts', 'pieces.ts', 'reference.ts'].map(f => strip(read('js', f)))
  .concat(['var __pieces = __reference;', strip(read('web', 'page.ts')), `__page.start(${JSON.stringify(sample)}, ${JSON.stringify(lang)}, 'pieces');`])
  .join('\n;\n');
const html = read('web', 'editor.html')
  .replace('/*TITLE*/', () => 'Editor de bolso')
  .replace('/*STYLE*/', () => read('web', 'editor.css'))
  .replace('/*SCRIPT*/', () => script.replaceAll('</script', '<\\/script'));
writeFileSync(out, html);
console.log(out);
