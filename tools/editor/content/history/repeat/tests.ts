// en: Dot tests. A command here is written as the command reader returns it.
// pt: Testes do ponto. Um comando aqui está escrito como o leitor de comandos o devolve.

const words: VimWords = {
  keys: c => T(`${JSON.stringify(c.lines)}, cursor at ${c.at.row},${c.at.col}: ${c.keys}`, `${JSON.stringify(c.lines)}, cursor em ${c.at.row},${c.at.col}: ${c.keys}`),
  result: T('text, cursor and register, as Vim leaves them', 'texto, cursor e registrador, como o Vim deixa'),
  all: n => T(`${n} cases match Vim`, `${n} casos iguais aos do Vim`),
};

function command(count: number | null, op: string | null, motion: string | null, arg: string | null = null, action: string | null = null): Command {
  return { count, op, motion, arg, action };
}

function show(c: Command): string {
  return `${c.count ?? ''}${c.action ?? ''}${c.op ?? ''}${c.motion === '_' ? c.op : c.motion ?? ''}${c.arg ?? ''}`;
}

function changes(t: TestContext, P: TestPieces, c: Command, expected: boolean): void {
  t.expect(`isChange(${show(c)})`, () => P.isChange(c), expected);
}

function keys(t: TestContext, P: TestPieces, c: Command, typed: string[], count: number | null, expected: string[]): void {
  const label = `dotKeys(${show(c)}${typed.length ? ' + ' + typed.join('') : ''}, ${count})`;
  t.expect(label, () => P.dotKeys({ command: c, typed }, count), expected);
}

test(T('d and c are changes, y is not', 'd e c são mudanças, y não'), (t, P) => {
  changes(t, P, command(null, 'd', 'w'), true);
  changes(t, P, command(2, 'c', 'iw'), true);
  changes(t, P, command(null, 'y', '_'), false);
  changes(t, P, command(3, null, 'j'), false);
});

test(T('Entering Insert mode and putting are changes', 'Entrar no modo Inserção e colar são mudanças'), (t, P) => {
  for (const a of ['i', 'a', 'I', 'A', 'o', 'O', 'p', 'P']) changes(t, P, command(null, null, null, null, a), true);
  for (const a of ['u', '<C-r>', '.', ':']) changes(t, P, command(null, null, null, null, a), false);
});

test(T('The keys of an operator and its motion', 'As teclas de um operador e do movimento dele'), (t, P) => {
  keys(t, P, command(null, 'd', 'w'), [], null, ['d', 'w']);
  keys(t, P, command(null, 'd', 't', ')'), [], null, ['d', 't', ')']);
  keys(t, P, command(null, 'd', 'gE'), [], null, ['d', 'g', 'E']);
  keys(t, P, command(null, 'c', 'i"'), [], null, ['c', 'i', '"']);
});

test(T('A whole line is the operator twice', 'Uma linha inteira é o operador duas vezes'), (t, P) => {
  keys(t, P, command(null, 'd', '_'), [], null, ['d', 'd']);
  keys(t, P, command(3, 'c', '_'), ['x', '<Esc>'], null, ['3', 'c', 'c', 'x', '<Esc>']);
});

test(T('What was typed comes after the command', 'O que foi digitado vem depois do comando'), (t, P) => {
  keys(t, P, command(null, 'c', 'w'), ['a', 'z', 'u', 'l', '<Esc>'], null, ['c', 'w', 'a', 'z', 'u', 'l', '<Esc>']);
  keys(t, P, command(null, null, null, null, 'A'), ['!', '<Esc>'], null, ['A', '!', '<Esc>']);
  keys(t, P, command(null, null, null, null, 'o'), ['x', '<CR>', 'y', '<Esc>'], null, ['o', 'x', '<CR>', 'y', '<Esc>']);
});

test(T('A count before the dot replaces the old one', 'Uma contagem antes do ponto troca a antiga'), (t, P) => {
  keys(t, P, command(2, 'd', 'w'), [], null, ['2', 'd', 'w']);
  keys(t, P, command(2, 'd', 'w'), [], 3, ['3', 'd', 'w']);
  keys(t, P, command(null, 'd', 'w'), [], 12, ['1', '2', 'd', 'w']);
  keys(t, P, command(null, null, null, null, 'p'), [], 2, ['2', 'p']);
  keys(t, P, command(10, 'd', 'l'), [], null, ['1', '0', 'd', 'l']);
});

test(T('1. is a count too', '1. também é uma contagem'), (t, P) => {
  const ed = openEditor(P, ['a b c d e f'], { row: 0, col: 0 });
  t.do('2dw', () => ed.send('2dw'), () => screenOf(ed));
  t.do('1.', () => ed.send('1.'), () => screenOf(ed));
  t.expect(T('the text, one word shorter and not two', 'o texto, com uma palavra a menos e não duas'), () => ed.lines(), ['d e f']);
});

test(T('d1G is not dG', 'd1G não é dG'), (t, P) => {
  keys(t, P, command(1, 'd', 'G'), [], null, ['1', 'd', 'G']);
  keys(t, P, command(null, 'd', 'G'), [], 1, ['1', 'd', 'G']);
});

test(T('dotKeys leaves the change as it was', 'dotKeys deixa a mudança como estava'), (t, P) => {
  const change = { command: command(null, 'c', 'w'), typed: ['x', '<Esc>'] };
  t.expect(T('dotKeys(cw + x<Esc>, null), the second time', 'dotKeys(cw + x<Esc>, null), pela segunda vez'), () => {
    P.dotKeys(change, null);
    return P.dotKeys(change, null);
  }, ['c', 'w', 'x', '<Esc>']);
  t.expect('change.typed', () => change.typed, ['x', '<Esc>']);
  const twice = { command: command(2, 'd', 'w'), typed: [] };
  t.expect(T('dotKeys(2dw, 3), and then dotKeys(2dw, null)', 'dotKeys(2dw, 3), e depois dotKeys(2dw, null)'), () => {
    P.dotKeys(twice, 3);
    return P.dotKeys(twice, null);
  }, ['2', 'd', 'w']);
});

test(T('The dot repeats like the one in Vim', 'O ponto repete como o do Vim'), (t, P) => {
  checkVim(t, P, vimCases(c => c.group === 'dot'), words);
});
