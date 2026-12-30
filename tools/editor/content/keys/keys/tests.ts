// en: Key tests. An event here has only the fields keyName reads.
// pt: Testes das teclas. Um evento aqui tem só os campos que keyName lê.

const words: VimWords = {
  keys: c => T(`${JSON.stringify(c.lines)}, cursor at ${c.at.row},${c.at.col}: ${c.keys}`, `${JSON.stringify(c.lines)}, cursor em ${c.at.row},${c.at.col}: ${c.keys}`),
  result: T('text, cursor and register, as Vim leaves them', 'texto, cursor e registrador, como o Vim deixa'),
  all: n => T(`${n} cases match Vim`, `${n} casos iguais aos do Vim`),
};

function press(key: string, mods: { ctrlKey?: boolean; altKey?: boolean; metaKey?: boolean } = {}) {
  return { key, ctrlKey: false, altKey: false, metaKey: false, ...mods };
}

test(T('A character key is its own name', 'Uma tecla de caractere é o próprio nome'), (t, P) => {
  t.expect("keyName({ key: 'x' })", () => P.keyName(press('x')), 'x');
  t.expect(T("keyName({ key: 'X' }), with Shift", "keyName({ key: 'X' }), com Shift"), () => P.keyName(press('X')), 'X');
  t.expect("keyName({ key: '$' })", () => P.keyName(press('$')), '$');
  t.expect("keyName({ key: ' ' })", () => P.keyName(press(' ')), ' ');
  t.expect("keyName({ key: 'ç' })", () => P.keyName(press('ç')), 'ç');
  t.expect(T("keyName({ key: '©', altKey: true }), Option already changed the character", "keyName({ key: '©', altKey: true }), o Option já trocou o caractere"), () => P.keyName(press('©', { altKey: true })), '©');
  t.expect("keyName({ key: '<' })", () => P.keyName(press('<')), '<');
  t.expect(T("keyName({ key: '[', altKey: true }), Option-5 on a German keyboard", "keyName({ key: '[', altKey: true }), Option-5 num teclado alemão"), () => P.keyName(press('[', { altKey: true })), '[');
});

test(T('Named keys use the notation of Vim', 'Teclas com nome usam a notação do Vim'), (t, P) => {
  t.expect("keyName({ key: 'Escape' })", () => P.keyName(press('Escape')), '<Esc>');
  t.expect("keyName({ key: 'Enter' })", () => P.keyName(press('Enter')), '<CR>');
  t.expect("keyName({ key: 'Backspace' })", () => P.keyName(press('Backspace')), '<BS>');
  t.expect("keyName({ key: 'Tab' })", () => P.keyName(press('Tab')), '<Tab>');
  t.expect("keyName({ key: 'Delete' })", () => P.keyName(press('Delete')), '<Del>');
  t.expect("keyName({ key: 'ArrowLeft' })", () => P.keyName(press('ArrowLeft')), '<Left>');
  t.expect("keyName({ key: 'ArrowRight' })", () => P.keyName(press('ArrowRight')), '<Right>');
  t.expect("keyName({ key: 'ArrowUp' })", () => P.keyName(press('ArrowUp')), '<Up>');
  t.expect("keyName({ key: 'ArrowDown' })", () => P.keyName(press('ArrowDown')), '<Down>');
});

test(T('Control makes <C-x>, and Ctrl-[ is Escape', 'Control faz <C-x>, e Ctrl-[ é Escape'), (t, P) => {
  t.expect("keyName({ key: 'r', ctrlKey: true })", () => P.keyName(press('r', { ctrlKey: true })), '<C-r>');
  t.expect("keyName({ key: 'R', ctrlKey: true })", () => P.keyName(press('R', { ctrlKey: true })), '<C-r>');
  t.expect("keyName({ key: '[', ctrlKey: true })", () => P.keyName(press('[', { ctrlKey: true })), '<Esc>');
  t.expect("keyName({ key: 'Control', ctrlKey: true })", () => P.keyName(press('Control', { ctrlKey: true })), null);
});

test(T('What the editor ignores', 'O que o editor ignora'), (t, P) => {
  t.expect(T("keyName({ key: 'c', metaKey: true }), Command belongs to the app", "keyName({ key: 'c', metaKey: true }), o Command é do app"), () => P.keyName(press('c', { metaKey: true })), null);
  t.expect("keyName({ key: 'f', ctrlKey: true, metaKey: true })", () => P.keyName(press('f', { ctrlKey: true, metaKey: true })), null);
  t.expect("keyName({ key: 'ArrowLeft', metaKey: true })", () => P.keyName(press('ArrowLeft', { metaKey: true })), null);
  t.expect("keyName({ key: 'ArrowLeft', ctrlKey: true })", () => P.keyName(press('ArrowLeft', { ctrlKey: true })), null);
  t.expect(T("keyName({ key: 'Dead' }), a dead key waits for the next one", "keyName({ key: 'Dead' }), a tecla morta espera a próxima"), () => P.keyName(press('Dead')), null);
  t.expect("keyName({ key: 'Shift' })", () => P.keyName(press('Shift')), null);
  t.expect("keyName({ key: 'F5' })", () => P.keyName(press('F5')), null);
  t.expect("keyName({ key: 'Home' })", () => P.keyName(press('Home')), null);
  t.expect("keyName({ key: 'CapsLock' })", () => P.keyName(press('CapsLock')), null);
  t.expect("keyName({ key: 'c' })", () => P.keyName(press('c')), 'c');
});

test(T('parseKeys reads names between < and >', 'parseKeys lê nomes entre < e >'), (t, P) => {
  t.expect("parseKeys('d2w')", () => P.parseKeys('d2w'), ['d', '2', 'w']);
  t.expect("parseKeys('cwazul<Esc>')", () => P.parseKeys('cwazul<Esc>'), ['c', 'w', 'a', 'z', 'u', 'l', '<Esc>']);
  t.expect("parseKeys('i<cr><esc>')", () => P.parseKeys('i<cr><esc>'), ['i', '<CR>', '<Esc>']);
  t.expect("parseKeys('u<C-r><C-R>')", () => P.parseKeys('u<C-r><C-R>'), ['u', '<C-r>', '<C-r>']);
  t.expect("parseKeys('a<BS><Tab>')", () => P.parseKeys('a<BS><Tab>'), ['a', '<BS>', '<Tab>']);
  t.expect("parseKeys('<Del><Left><Right><Up><Down>')", () => P.parseKeys('<Del><Left><Right><Up><Down>'), ['<Del>', '<Left>', '<Right>', '<Up>', '<Down>']);
  t.expect("parseKeys('<C-6>')", () => P.parseKeys('<C-6>'), ['<C-6>']);
});

test(T('A < that starts no name is the key <', 'Um < que não começa nome é a tecla <'), (t, P) => {
  t.expect("parseKeys('f<')", () => P.parseKeys('f<'), ['f', '<']);
  t.expect("parseKeys('a<b')", () => P.parseKeys('a<b'), ['a', '<', 'b']);
  t.expect("parseKeys('<lt>')", () => P.parseKeys('<lt>'), ['<']);
  t.expect("parseKeys('<x>')", () => P.parseKeys('<x>'), ['<', 'x', '>']);
  t.expect("parseKeys('i<b>um</b><Esc>')", () => P.parseKeys('i<b>um</b><Esc>'), ['i', '<', 'b', '>', 'u', 'm', '<', '/', 'b', '>', '<Esc>']);
  t.expect("parseKeys('df<<Esc>')", () => P.parseKeys('df<<Esc>'), ['d', 'f', '<', '<Esc>']);
});

test(T('The editor reads the keys of Vim tests', 'O editor lê as teclas dos testes do Vim'), (t, P) => {
  checkVim(t, P, vimCases(c => c.keys.includes('<')), words);
});
