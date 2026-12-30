// Compara o motor de referência com o Vim deste Mac: cada comando em cada posição de cada texto.
// Mostra as divergências e, com --write, grava os casos que os testes das peças usam em
// Resources/editor/js/vimcases.ts.
//
//   node tools/editor/conform.mjs              todos os grupos
//   node tools/editor/conform.mjs words ops    só alguns grupos
//   node tools/editor/conform.mjs --write      e grava os casos

import { writeFileSync } from 'node:fs';
import { join } from 'node:path';
import { chunks, engine, root, runCase } from './engine.mjs';
import { runVim } from './vim.mjs';

export const TEXTS = [
  ['um dois tres'],
  ['um.dois', 'x'],
  ['a b'],
  ['um   dois'],
  ['  foo(bar, baz);', '  qux'],
  ['abc', '', 'def ghi'],
  ['cor = "verde"', 'x = (a + (b * c))'],
  ['it\'s a "quoted" word', 'end.'],
  ['if (x) {', '    y = 1;', '}', 'z'],
  ['para um', 'dois', '', 'tres', 'quatro', '', '', 'cinco'],
  ['a..b', 'c'],
  ['', 'x y', ''],
  ['ação já é', 'fim'],
  ['foo_bar baz-qux  ', '  end'],
  ['a "b" "c"', 'say "x\\"y" ok'],
  ['f(a, [b, {c}])', '<x> y'],
  ['f() "" {}', 'um dois.'],
];

export const GROUPS = {
  cursor: ['h', 'l', 'j', 'k', '0', '^', '$', '3l', '2h', '2j', '9k', 'gg', 'G', '2G', 'jj', 'jk', '$j', 'kl', '3$'],
  words: ['w', 'W', 'b', 'B', 'e', 'E', 'ge', 'gE', '2w', '3w', '2b', '2e', '3E', '2ge', 'wb', 'eb', 'we'],
  find: ['fo', 'to', 'Fo', 'To', 'f ', 'fa', 'fa;', 'fa,', 'ta;', 'ta,', 'Ta;', '2fa', 'f)', '%', 'd%', 'dfo', 'dto', 'dFo', 'dTo', 'cta<Esc>'],
  insert: ['iX<Esc>', 'aX<Esc>', 'IX<Esc>', 'AX<Esc>', 'oX<Esc>', 'OX<Esc>', 'a<CR><Esc>', 'i<BS><Esc>', 'a<BS><BS>Y<Esc>', '3iab<Esc>', '2oX<Esc>', 'A<CR>z<Esc>', 'i<CR><BS><Esc>'],
  ops: ['dw', 'dW', 'de', 'dE', 'db', 'dB', 'dge', 'd2w', 'd3w', '2dw', '2d3w', 'cwX<Esc>', 'cWX<Esc>', 'ceX<Esc>', 'cbX<Esc>', 'c2wX<Esc>', 'yw', 'ye', 'yb', 'dd', 'yy', 'ccX<Esc>', 'dj', 'dk', 'd$', 'd0', 'd^', 'x', 'X', 'D', 'CX<Esc>', 'sX<Esc>', 'Y', 'dl', 'dh', '3x', 'd3l', 'dG', 'dgg', 'yj', 'yk', 'cjX<Esc>', '2dd', '3dd', 'y$', 'yl', 'dfo'],
  put: ['ywP', 'yyp', 'yyP', 'ddp', 'xp', 'dwP', 'ywp', 'yy2p', 'x2P', 'yiwP', 'dwwP', 'yjp', 'ddP', 'y$p', 'dd2p'],
  objects: ['diw', 'daw', 'diW', 'daW', 'ciwX<Esc>', 'yiw', 'yaw', 'di"', 'da"', 'ci"X<Esc>', 'yi"', 'di\'', 'di(', 'da(', 'di{', 'da{', 'dib', 'di[', 'da[', 'di<', 'dip', 'dap', 'yip', 'yap', '2diw', 'd2aw', 'd3iw', 'd2i(', 'ci(X<Esc>', 'diB', 'ca"X<Esc>', 'dap', 'd2ap', 'd2ip', 'd2i"', 'ci{X<Esc>u', 'jdi"k'],
  undo: ['xu', 'ddu', 'dwu', 'cwX<Esc>u', 'oX<Esc>u', 'OX<Esc>u', 'ddpu', 'xxuu', 'xu<C-r>', 'ddu<C-r>', 'AX<Esc>AY<Esc>uu<C-r>', 'yyPu', 'dGu', 'jddu', 'xjxu', 'xjxuu', 'u', '<C-r>', 'xu<C-r><C-r>', 'dwwdwuu<C-r>', 'yyp<C-r>u', 'oX<Esc>u<C-r>', 'ddkPu',
    // Mudanças que deixam o texto igual também contam no desfazer.
    'cwum<Esc>u', 'xcwX<Esc>.uu', 'xiX<BS><Esc>u', 'xi<Esc>u', 'xch<Esc>u', 'xD.u'],
  mixed: ['cjX<Esc>u', 'xpu', 'ywPu', 'yiwpu', 'Ppu', 'dwu.', 'S<Esc>u', 'SX<Esc>u', 'DjD', 'D.', 'A!<Esc>j.', 'I-<Esc>j.', 'ciw<Esc>', 'c$<Esc>u', '3ddu', 'd2ju', 'dap.', 'daw.', 'di(.', 'yyjp.', 'x$p', '2yyjP', 'cc<Esc>', 'O<Esc>', 'o<Esc>u', 'xxxuu<C-r>', '5x', '9dd', 'd9w', 'c9wX<Esc>', '2.', 'fa;;', 'dt.', 'yt;P', 'df(u', 'ct)X<Esc>', '%x', 'd2e', 'de.', 'gEx', 'dge.'],
  dot: ['x.', 'dw.', 'cwX<Esc>w.', 'AX<Esc>j.', 'dd.', '2x3.', 'ddp.', 'oX<Esc>.', 'ciwX<Esc>w.', 'xu.', 'd2w.', 'x2.', '3x.', 'iab<Esc>.', 'yyp.', 'dd.u', 'chX<Esc>', 'yiwdh',
    // Um ponto que falha: o resto das teclas não vale, e a mudança continua guardada.
    'ci"X<Esc>jw.', 'ci"azul<Esc>jw..', 'ct)X<Esc>j.', 'ca"dd<Esc>j.u', 'ci(X<Esc>j.', '2ddG.k.', 'cfo.dd<Esc>j.', 'd3wG5.gg.', 'dkgg.', '10x.', 'da"j.k.'],
};

/* Casos que entram sempre na amostra: cada um recusa uma resposta errada que os outros deixavam passar.
   [grupo, linhas, linha, coluna, teclas]. */
export const PINNED = [
  ['cursor', ['um', ''], 0, 0, '1G'],
  ['words', ['', '', 'um', ''], 2, 0, 'b'],
  ['words', ['0 Zz`a_9', 'é@['], 0, 1, '5w'],
  ['words', ['  foo(bar, baz);', '  qux'], 0, 1, 'b'],
  ['find', ['um', ''], 0, 0, '1%'],
  ['find', ['f(a'], 0, 1, 'Fa,'],
  ['find', ['x = foo(bar)'], 0, 0, 'y%'],
  ['find', ['f(a'], 0, 0, '%'],
  ['find', ['a'], 0, 0, 'd50%'],
  ['find', ['f(a'], 0, 0, 'Ta,'],
  ['find', ['', 'x y', ''], 0, 0, '34%'],
  ['ops', ['a'], 0, 0, 'yl'],
  ['ops', ['', '', 'um', ''], 0, 0, 'd^'],
  ['ops', ['', '', 'um', ''], 1, 0, 'd2ge'],
  ['ops', ['  '], 0, 1, 'dB'],
  ['ops', ['  '], 0, 1, 'dge'],
  ['ops', ['', '', 'um', ''], 2, 1, 'd2b'],
  ['ops', [''], 0, 0, 'Y'],
  ['ops', ['a'], 0, 0, 'Y'],
  ['objects', ['it\'s \'ab\' x', '`c` d'], 1, 0, 'da`'],
  ['objects', ['a "b" "c"', 'say "x\\"y" ok'], 0, 6, 'da"'],
  ['objects', ['para um', 'dois', '', 'tres', 'quatro', '', '', 'cinco'], 5, 0, 'd3iw'],
  ['objects', ['it\'s \'ab\' x', '`c` d'], 0, 6, 'yi\''],
  ['objects', ['', '', 'um', ''], 1, 0, 'yip'],
  ['objects', ['', '', 'um', ''], 0, 0, 'yaw'],
  ['objects', ['x', '  ', '', 'y'], 0, 0, 'd3aw'],
  ['objects', ['a "b c'], 0, 2, 'di"'],
  ['objects', ['a "b" "c"', 'say "x\\"y" ok'], 1, 4, 'yi"'],
  ['objects', [''], 0, 0, 'yap'],
  ['objects', ['a'], 0, 0, '2diw'],
  ['objects', ['f(a'], 0, 0, 'ya('],
  ['objects', ['', '', 'um', ''], 0, 0, 'd3ap'],
  ['objects', ['x', '  ', '', 'y'], 3, 0, 'dap'],
  ['objects', ['{', '  a', '', '}'], 3, 0, 'diB'],
  ['objects', ['it\'s \'ab\' x', '`c` d'], 1, 1, 'di`'],
  ['objects', ['f() "" {}', 'um dois.'], 0, 4, 'di"'],
  ['objects', ['it\'s a "quoted" word', 'end.'], 0, 0, 'da"'],
  ['undo', ['a'], 0, 0, 'xuu<C-r>'],
  ['undo', ['a'], 0, 0, 'xxuu<C-r><C-r>u'],
  ['mixed', ['a'], 0, 0, 'dTa'],
  ['dot', ['x', '  ', '', 'y'], 0, 0, 'dw.'],
];

export function positions(lines) {
  const out = [];
  lines.forEach((line, row) => {
    for (let col = 0; col < Math.max(line.length, 1); col++) out.push({ row, col });
  });
  return out;
}

export function cases(groups) {
  const all = [];
  for (const group of groups) {
    for (const keys of GROUPS[group]) {
      for (const lines of TEXTS) {
        for (const { row, col } of positions(lines)) all.push({ group, lines, row, col, keys });
      }
    }
  }
  for (const [group, lines, row, col, keys] of PINNED) {
    if (groups.includes(group)) all.push({ group, lines, row, col, keys, pinned: true });
  }
  return all;
}

const show = r => `${JSON.stringify(r.lines)} @${r.row},${r.col} reg=${JSON.stringify(r.reg)}${r.linewise ? 'V' : ''} ${r.mode}`;

function same(a, b) {
  return JSON.stringify(a.lines) === JSON.stringify(b.lines) && a.row === b.row && a.col === b.col
    && a.reg === b.reg && (a.reg === '' || a.linewise === b.linewise) && a.mode === b.mode;
}

if (import.meta.url === `file://${process.argv[1]}`) {
  const args = process.argv.slice(2);
  const write = args.includes('--write');
  const chosen = args.filter(a => !a.startsWith('--'));
  const groups = chosen.length ? chosen : Object.keys(GROUPS);
  let list = cases(groups);
  const started = Date.now();
  const ctx = engine();
  for (const c of list) c.chunks = chunks(ctx, c);
  const skipped = list.length;
  list = list.filter(c => c.chunks !== null);
  if (skipped !== list.length) console.log(`${skipped - list.length} casos com ponto sem mudança antes ficaram de fora`);
  const vim = runVim(list);
  // Os três buffers têm de dar o mesmo resultado: cada caso roda também com as linhas e com o gap.
  if (args.includes('--buffers')) {
    const more = [];
    list.forEach((c, i) => {
      for (const buffer of ['lines', 'gap']) more.push([{ ...c, buffer }, vim[i]]);
    });
    for (const [c, v] of more) {
      list.push(c);
      vim.push(v);
    }
  }
  let bad = 0;
  const byKeys = new Map();
  list.forEach((c, i) => {
    let mine;
    try {
      mine = runCase(ctx, c);
    } catch (e) {
      mine = { lines: ['💥 ' + e.message], row: -1, col: -1, reg: '', mode: '' };
    }
    if (!same(mine, vim[i])) {
      bad++;
      const n = (byKeys.get(c.keys) ?? 0) + 1;
      byKeys.set(c.keys, n);
      if (n <= 3) console.log(`✗ ${c.keys}  em ${JSON.stringify(c.lines)} @${c.row},${c.col}\n    vim:  ${show(vim[i])}\n    nosso: ${show(mine)}`);
    }
  });
  console.log(`\n${list.length} casos, ${bad} divergências (${((Date.now() - started) / 1000).toFixed(1)} s)`);
  if (byKeys.size) console.log('por comando:', [...byKeys].map(([k, n]) => `${k}:${n}`).join('  '));
  if (write && !bad) writeCases(list, vim);
  if (bad) process.exitCode = 1;
}

/* Os testes das peças não precisam dos 60 mil casos: de cada comando em cada texto fica uma posição,
   e só de metade dos textos, escolhidas por um hash fixo para o arquivo não mudar à toa. Os de PINNED vão todos. */
function hash(text) {
  let h = 2166136261;
  for (const ch of text) h = Math.imul(h ^ ch.codePointAt(0), 16777619) >>> 0;
  return h;
}

function writeCases(list, vim) {
  const picked = new Map();
  list.forEach((c, i) => {
    if (c.buffer) return;
    if (c.pinned) {
      picked.set(`${c.group}|${c.keys}|${JSON.stringify(c.lines)}@${c.row},${c.col}`, i);
      return;
    }
    const text = TEXTS.indexOf(c.lines);
    const key = `${c.group}|${c.keys}|${text}`;
    if (hash(key) % 2 === 1) return;
    const all = positions(c.lines);
    const want = all[hash(key + '@') % all.length];
    if (c.row === want.row && c.col === want.col) picked.set(key, i);
  });
  const rows = [...picked.values()].map(i => {
    const c = list[i];
    return [c.group, c.lines, c.row, c.col, c.keys, vim[i].lines, vim[i].row, vim[i].col, vim[i].reg, vim[i].linewise];
  });
  const body = '/* Gerado por tools/editor/conform.mjs a partir do Vim 9.1 deste Mac: não edite à mão. Cada caso:\n'
    + '   [grupo, linhas, linha, coluna, teclas, linhas depois, linha, coluna, registrador, por linha]. */\n\n'
    + 'var VIM_CASES: [string, string[], number, number, string, string[], number, number, string, boolean][] = [\n'
    + rows.map(r => JSON.stringify(r)).join(',\n') + ',\n];\n';
  writeFileSync(join(root, 'js', 'vimcases.ts'), body);
  console.log(`gravados ${rows.length} casos em Resources/editor/js/vimcases.ts`);
}
