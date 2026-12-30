// Tests of the first piece: the file, its lines, and the editor running on them.

const words: VimWords = {
  keys: c => `${JSON.stringify(c.lines)}, cursor at ${c.at.row},${c.at.col}: ${c.keys}`,
  result: 'text, cursor and register, as Vim leaves them',
  all: n => `${n} cases match Vim`,
};

test('A file is text plus a final newline', (t, P) => {
  t.expect("openText('um\\ndois\\n')", () => P.openText('um\ndois\n'), { text: 'um\ndois', finalNewline: true });
  t.expect("openText('um\\ndois')", () => P.openText('um\ndois'), { text: 'um\ndois', finalNewline: false });
  t.expect("openText('')", () => P.openText(''), { text: '', finalNewline: false });
  t.expect("openText('\\n')", () => P.openText('\n'), { text: '', finalNewline: true });
});

test('Saving gives back the same bytes', (t, P) => {
  for (const content of ['um\ndois\n', 'um\ndois', '', '\n', '\n\n', 'a\n\nb\n']) {
    t.expect(`saveText(...openText(${JSON.stringify(content)}))`, () => {
      const opened = P.openText(content);
      return P.saveText(opened.text, opened.finalNewline);
    }, content);
  }
  t.expect("saveText('um\\ndois', true)", () => P.saveText('um\ndois', true), 'um\ndois\n');
});

test('Lines are what sits between the newlines', (t, P) => {
  t.expect("new LineBuffer('um\\ndois\\n\\ntres').lines", () => new P.LineBuffer('um\ndois\n\ntres').lines, ['um', 'dois', '', 'tres']);
  t.expect("new LineBuffer('').lines", () => new P.LineBuffer('').lines, ['']);
  t.expect("new LineBuffer('um\\ndois').length", () => new P.LineBuffer('um\ndois').length, 7);
  t.expect("new LineBuffer('\\n').length", () => new P.LineBuffer('\n').length, 1);
  t.expect("new LineBuffer('a😀\\nb').length: the emoji counts 2, as in a string", () => new P.LineBuffer('a😀\nb').length, 5);
});

test('slice reads across lines', (t, P) => {
  const text = 'um\ndois\ntres';
  t.expect('slice(0, 2)', () => new P.LineBuffer(text).slice(0, 2), 'um');
  t.expect('slice(1, 5)', () => new P.LineBuffer(text).slice(1, 5), 'm\ndo');
  t.expect('slice(2, 3)', () => new P.LineBuffer(text).slice(2, 3), '\n');
  t.expect('slice(0, 12)', () => new P.LineBuffer(text).slice(0, 12), text);
  t.expect('slice(4, 4)', () => new P.LineBuffer(text).slice(4, 4), '');
});

test('insert inside a line, and at its end', (t, P) => {
  t.expect("insert(1, 'X')", () => {
    const b = new P.LineBuffer('um\ndois');
    b.insert(1, 'X');
    return b.lines;
  }, ['uXm', 'dois']);
  t.expect("insert(7, '!')", () => {
    const b = new P.LineBuffer('um\ndois');
    b.insert(7, '!');
    return b.lines;
  }, ['um', 'dois!']);
  t.expect("insert(3, '>')", () => {
    const b = new P.LineBuffer('um\ndois');
    b.insert(3, '>');
    return b.lines;
  }, ['um', '>dois']);
});

test('A newline in the inserted text splits the line', (t, P) => {
  t.expect("insert(1, 'a\\nb')", () => {
    const b = new P.LineBuffer('um\ndois');
    b.insert(1, 'a\nb');
    return b.lines;
  }, ['ua', 'bm', 'dois']);
  t.expect("insert(2, '\\n')", () => {
    const b = new P.LineBuffer('um\ndois');
    b.insert(2, '\n');
    return b.lines;
  }, ['um', '', 'dois']);
  t.expect("insert(0, 'zero\\n')", () => {
    const b = new P.LineBuffer('');
    b.insert(0, 'zero\n');
    return b.lines;
  }, ['zero', '']);
  t.expect("insert(1, 'a\\nb\\n\\nc')", () => {
    const b = new P.LineBuffer('um\ndois');
    b.insert(1, 'a\nb\n\nc');
    return b.lines;
  }, ['ua', 'b', '', 'cm', 'dois']);
});

test('delete across lines joins them', (t, P) => {
  t.expect('delete(1, 5)', () => {
    const b = new P.LineBuffer('um\ndois\ntres');
    b.delete(1, 5);
    return b.lines;
  }, ['uis', 'tres']);
  t.expect('delete(2, 3): the newline only', () => {
    const b = new P.LineBuffer('um\ndois\ntres');
    b.delete(2, 3);
    return b.lines;
  }, ['umdois', 'tres']);
  t.expect('delete(0, 12)', () => {
    const b = new P.LineBuffer('um\ndois\ntres');
    b.delete(0, 12);
    return b.lines;
  }, ['']);
});

test('The editor runs on your LineBuffer', (t, P) => {
  checkVim(t, P, vimCases(c => c.group === 'ops' || c.group === 'insert'), words, 'lines');
});
