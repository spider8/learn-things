// Runs cases in this Mac's Vim (/usr/bin/vim, with no configuration) and returns what it did: the
// text, the cursor, the unnamed register and the mode. Each case starts with an empty undo history,
// an empty register and no f/t search.

import { execFileSync } from 'node:child_process';
import { mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';

const SPECIAL = { '<Esc>': '\\<Esc>', '<CR>': '\\<CR>', '<BS>': '\\<BS>', '<Tab>': '\\<Tab>', '<Del>': '\\<Del>', '<C-r>': '\\<C-r>' };

/* The keys in the course notation become a Vim string in double quotes. */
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
        // One :normal per command, with undo broken between them: inside a single :normal, Vim
        // joins all changes into one block, and u would undo everything at once. It is silent, not
        // silent!: with the !, a command that fails doesn't discard the keys that come after it,
        // and the dot that fails types the rest as commands, which Vim doesn't do to someone at the
        // keyboard.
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
