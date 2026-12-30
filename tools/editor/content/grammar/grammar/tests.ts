// en: Command reader tests. Keys are written in the notation of the tests, and read by parseKeys.
// pt: Testes do leitor de comandos. As teclas estão na notação dos testes, lidas pelo parseKeys.

const words: VimWords = {
  keys: c => T(`${JSON.stringify(c.lines)}, cursor at ${c.at.row},${c.at.col}: ${c.keys}`, `${JSON.stringify(c.lines)}, cursor em ${c.at.row},${c.at.col}: ${c.keys}`),
  result: T('text, cursor and register, as Vim leaves them', 'texto, cursor e registrador, como o Vim deixa'),
  all: n => T(`${n} cases match Vim`, `${n} casos iguais aos do Vim`),
};

function done(count: number | null, op: string | null, motion: string | null, arg: string | null = null, action: string | null = null): Parsed {
  return { status: 'done', command: { count, op, motion, arg, action } };
}

const pending: Parsed = { status: 'pending' };
const invalid: Parsed = { status: 'invalid' };

function reads(t: TestContext, P: TestPieces, keys: string, expected: Parsed): void {
  t.expect(`parseCommand(${JSON.stringify(P.parseKeys(keys))})`, () => P.parseCommand(P.parseKeys(keys)), expected);
}

test(T('A motion or an action alone', 'Um movimento ou uma ação sozinhos'), (t, P) => {
  reads(t, P, 'w', done(null, null, 'w'));
  reads(t, P, '3j', done(3, null, 'j'));
  reads(t, P, 'i', done(null, null, null, null, 'i'));
  reads(t, P, '2p', done(2, null, null, null, 'p'));
  reads(t, P, '<C-r>', done(null, null, null, null, '<C-r>'));
});

test(T('An operator waits for its motion', 'Um operador espera o movimento dele'), (t, P) => {
  reads(t, P, 'd', pending);
  reads(t, P, 'd2', pending);
  reads(t, P, 'dw', done(null, 'd', 'w'));
  reads(t, P, 'y$', done(null, 'y', '$'));
  reads(t, P, '2', pending);
});

test(T('Doubling the operator means the line', 'Dobrar o operador quer dizer a linha'), (t, P) => {
  reads(t, P, 'dd', done(null, 'd', '_'));
  reads(t, P, 'cc', done(null, 'c', '_'));
  reads(t, P, '3yy', done(3, 'y', '_'));
});

test(T('Counts multiply', 'As contagens se multiplicam'), (t, P) => {
  reads(t, P, '2d3w', done(6, 'd', 'w'));
  reads(t, P, 'd3w', done(3, 'd', 'w'));
  reads(t, P, '2dw', done(2, 'd', 'w'));
  reads(t, P, '10j', done(10, null, 'j'));
  reads(t, P, '1G', done(1, null, 'G'));
});

test(T('0 is a motion unless it continues a count', '0 é um movimento, a não ser que continue uma contagem'), (t, P) => {
  reads(t, P, '0', done(null, null, '0'));
  reads(t, P, 'd0', done(null, 'd', '0'));
  reads(t, P, '20G', done(20, null, 'G'));
});

test(T('f, t and g read one more key', 'f, t e g leem mais uma tecla'), (t, P) => {
  reads(t, P, 'f', pending);
  reads(t, P, 'fx', done(null, null, 'f', 'x'));
  reads(t, P, 'dt)', done(null, 'd', 't', ')'));
  reads(t, P, 'F', pending);
  reads(t, P, 'Fx', done(null, null, 'F', 'x'));
  reads(t, P, 'T', pending);
  reads(t, P, 'cTx', done(null, 'c', 'T', 'x'));
  reads(t, P, 'g', pending);
  reads(t, P, 'gg', done(null, null, 'gg'));
  reads(t, P, 'dge', done(null, 'd', 'ge'));
  reads(t, P, 'gx', invalid);
  reads(t, P, '3fx', done(3, null, 'f', 'x'));
  reads(t, P, '2d3t)', done(6, 'd', 't', ')'));
  reads(t, P, 'f3', done(null, null, 'f', '3'));
});

test(T('i and a after an operator start a text object', 'i e a depois de um operador começam um objeto de texto'), (t, P) => {
  reads(t, P, 'di', pending);
  reads(t, P, 'diw', done(null, 'd', 'iw'));
  reads(t, P, 'ca"', done(null, 'c', 'a"'));
  reads(t, P, 'di)', done(null, 'd', 'i('));
  reads(t, P, 'yib', done(null, 'y', 'i('));
  reads(t, P, 'daB', done(null, 'd', 'a{'));
  reads(t, P, 'diz', invalid);
});

test(T('A text object keeps the count too', 'Um objeto de texto também guarda a contagem'), (t, P) => {
  reads(t, P, 'd3iw', done(3, 'd', 'iw'));
  reads(t, P, '2ci"', done(2, 'c', 'i"'));
  reads(t, P, '2d3a(', done(6, 'd', 'a('));
});

test(T('Every word of the grammar is known', 'Toda palavra da gramática é conhecida'), (t, P) => {
  const read = (keys: string): string => {
    const parsed = P.parseCommand(P.parseKeys(keys));
    if (parsed.status !== 'done') return `${keys} ${parsed.status}`;
    const c = parsed.command;
    return [c.op, c.motion ?? c.action].filter(Boolean).join(' ');
  };
  const each = (keys: string): string[] => keys.split(' ').map(read);
  t.expect(T('the motions', 'os movimentos'), () => each('h j k l 0 ^ $ G gg w W b B e E ge gE ; , %'), 'h j k l 0 ^ $ G gg w W b B e E ge gE ; , %'.split(' '));
  t.expect(T('the actions', 'as ações'), () => each('i a I A o O p P u <C-r> . :'), 'i a I A o O p P u <C-r> . :'.split(' '));
  t.expect(T('the shortcuts: x X D C s S Y', 'os atalhos: x X D C s S Y'), () => each('x X D C s S Y'), ['d l', 'd h', 'd $', 'c $', 'c l', 'c _', 'y _']);
  t.expect(T('the objects after di', 'os objetos depois de di'), () => each('diw diW dip di" di\' di`'), ['d iw', 'd iW', 'd ip', 'd i"', "d i'", 'd i`']);
  t.expect(T('the brackets after da', 'os parênteses depois de da'), () => each('da( da) dab da[ da] da{ da} daB da<lt> da>'), ['d a(', 'd a(', 'd a(', 'd a[', 'd a[', 'd a{', 'd a{', 'd a{', 'd a<', 'd a<']);
});

test(T('Shortcuts, <Esc> and unknown keys', 'Atalhos, <Esc> e teclas desconhecidas'), (t, P) => {
  reads(t, P, 'x', done(null, 'd', 'l'));
  reads(t, P, '3x', done(3, 'd', 'l'));
  reads(t, P, 'D', done(null, 'd', '$'));
  reads(t, P, 'Y', done(null, 'y', '_'));
  reads(t, P, 'd2<Esc>', { status: 'cancel' });
  reads(t, P, 'f<Esc>', { status: 'cancel' });
  reads(t, P, '<Esc>', { status: 'cancel' });
  reads(t, P, 'Q', invalid);
  reads(t, P, 'dQ', invalid);
  reads(t, P, '3<Esc>', { status: 'cancel' });
});

test(T('After an operator, only its own key, a motion or an object', 'Depois de um operador, só a tecla dele, um movimento ou um objeto'), (t, P) => {
  for (const keys of ['dc', 'cy', 'yd', 'dp', 'cP', 'yo', 'du', 'd.', 'dx', 'cD', 'yY']) reads(t, P, keys, invalid);
  reads(t, P, 'dw', done(null, 'd', 'w'));
});

test(T('The editor reads commands like Vim', 'O editor lê comandos como o Vim'), (t, P) => {
  checkVim(t, P, vimCases(c => c.group === 'mixed' || c.group === 'ops'), words);
});
