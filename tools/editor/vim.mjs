// Roda casos no Vim deste Mac (/usr/bin/vim, sem configuração) e devolve o que ele fez: o texto,
// o cursor, o registrador sem nome e o modo. Cada caso começa com o histórico do desfazer vazio,
// o registrador vazio e sem busca de f/t.

import { execFileSync } from 'node:child_process';
import { mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';

const SPECIAL = { '<Esc>': '\\<Esc>', '<CR>': '\\<CR>', '<BS>': '\\<BS>', '<Tab>': '\\<Tab>', '<Del>': '\\<Del>', '<C-r>': '\\<C-r>' };

/* As teclas na notação do curso viram uma string do Vim entre aspas duplas. */
function vimKeys(notation) {
  let out = '';
  for (let i = 0; i < notation.length; ) {
    const special = Object.keys(SPECIAL).find(k => notation.startsWith(k, i));
    if (special) {
      out += SPECIAL[special];
      i += special.length;
    } else if (notation.startsWith('<lt>', i)) {
      out += '<';
      i += 4;
    } else {
      const ch = notation[i++];
      out += ch === '\\' ? '\\\\' : ch === '"' ? '\\"' : ch;
    }
  }
  return '"' + out + '"';
}

const vimString = s => "'" + s.replace(/'/g, "''") + "'";

export function runVim(cases) {
  const dir = mkdtempSync(join(tmpdir(), 'editor-vim-'));
  try {
    const out = join(dir, 'out.json');
    const lines = [
      'set encoding=utf-8',
      'scriptencoding utf-8',
      'set nocompatible backspace=indent,eol,start',
      'let s:out = []',
    ];
    for (const c of cases) {
      lines.push(
        'set undolevels=-1',
        'silent %delete _',
        `call setline(1, [${c.lines.map(vimString).join(', ')}])`,
        'set undolevels=1000',
        "call setreg('\"', '')",
        "call setcharsearch({'char': ''})",
        `call setcursorcharpos(${c.row + 1}, ${c.col + 1})`,
        // Um :normal por comando, com o desfazer quebrado entre eles: dentro de um :normal só, o
        // Vim junta todas as mudanças num bloco, e o u desfaria tudo de uma vez. É silent, e não silent!:
        // com o !, um comando que falha não descarta as teclas que vêm depois dele, e o ponto que falha
        // digita o resto como comandos, o que o Vim não faz com alguém ao teclado.
        ...(c.chunks ?? [c.keys]).flatMap(k => [`silent execute "normal! " . ${vimKeys(k)}`, 'let &undolevels = &undolevels']),
        "call add(s:out, [getline(1, '$'), line('.') - 1, charcol('.') - 1, getreg('\"'), getregtype('\"'), mode()])",
      );
    }
    lines.push(`call writefile([json_encode(s:out)], ${vimString(out)})`, 'qa!');
    const script = join(dir, 'cases.vim');
    writeFileSync(script, lines.join('\n') + '\n');
    execFileSync('/usr/bin/vim', ['-Nu', 'NONE', '-i', 'NONE', '-n', '-es', '-S', script], { stdio: 'ignore', timeout: 600000 });
    return JSON.parse(readFileSync(out, 'utf8')).map(([text, row, col, reg, type, mode]) => ({
      lines: text, row, col: Math.max(0, col), reg, linewise: type === 'V', mode: mode === 'n' || mode === 'c' ? 'normal' : mode,
    }));
  } finally {
    rmSync(dir, { recursive: true, force: true });
  }
}
