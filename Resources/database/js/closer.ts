/* As peças de referência da parte 5, mais perto do SQLite. Cada trecho entre dois marcadores
   "Checkpoint N" é a solução de um checkpoint, como em pieces.ts. Rodam depois de sql.ts, que tem
   os tipos e chama estas peças pelo nome. */

/* ---------- Checkpoint 17 ---------- */

// en: SQLite has five storage classes (NULL, INTEGER, REAL, TEXT and BLOB) and lets any column
// en: hold any of them. What a column has is an affinity: the class it prefers. A value that can
// en: become that class without losing anything is converted on the way in; one that cannot is
// en: kept as it came. A STRICT table refuses that second kind instead.
// pt: O SQLite tem cinco classes de armazenamento (NULL, INTEGER, REAL, TEXT e BLOB) e deixa
// pt: qualquer coluna guardar qualquer uma. O que a coluna tem é uma afinidade: a classe que ela
// pt: prefere. Um valor que vira essa classe sem perder nada é convertido na entrada; um que não
// pt: vira fica como veio. Uma tabela STRICT recusa esse segundo tipo.

// en: The five rules, in this order, on the declared type in upper case. The order matters:
// en: CHARINT has INT, so it is INTEGER before the rule for CHAR is tried.
// pt: As cinco regras, nesta ordem, sobre o tipo declarado em maiúsculas. A ordem importa: CHARINT
// pt: tem INT, então é INTEGER antes de a regra do CHAR ser tentada.
function typeAffinity(type: string, strict: boolean): Affinity {
  const t = type.toUpperCase();
  // en: In a STRICT table, ANY keeps every value as it came, even in a comparison.
  // pt: Numa tabela STRICT, ANY guarda todo valor como veio, até numa comparação.
  if (strict && t === 'ANY') return 'BLOB';
  if (t.includes('INT')) return 'INTEGER';
  if (t.includes('CHAR') || t.includes('CLOB') || t.includes('TEXT')) return 'TEXT';
  if (t.includes('BLOB') || t === '') return 'BLOB';
  if (t.includes('REAL') || t.includes('FLOA') || t.includes('DOUB')) return 'REAL';
  return 'NUMERIC';
}

// en: A text is a number when, apart from spaces around it, it is a decimal literal: an optional
// en: sign, digits with an optional point, and an optional exponent. '0x10', '1e' and 'Infinity'
// en: are not.
// pt: Um texto é um número quando, fora os espaços em volta, é um literal decimal: um sinal
// pt: opcional, algarismos com um ponto opcional e um expoente opcional. '0x10', '1e' e 'Infinity'
// pt: não são.
var NUMERIC_TEXT = /^[ \t\n\r\f\v]*[-+]?(\d+\.?\d*|\.\d+)([eE][-+]?\d+)?[ \t\n\r\f\v]*$/;

function applyAffinity(value: Value, affinity: Affinity): Value {
  if (value === null) return null;
  // en: TEXT turns numbers into text; text stays as it is.
  // pt: TEXT transforma números em texto; texto fica como está.
  if (affinity === 'TEXT') return typeof value === 'number' ? numberText(value) : value;
  // en: BLOB converts nothing, and a number already is what the other three want.
  // pt: BLOB não converte nada, e um número já é o que as outras três querem.
  if (affinity === 'BLOB' || typeof value === 'number') return value;
  return NUMERIC_TEXT.test(value) ? Number(value) : value;
}

// en: Before comparing, SQLite picks one affinity for both sides. A column has the affinity of its
// en: type; anything else (a value, a calculation) has none, which is null here.
// pt: Antes de comparar, o SQLite escolhe uma afinidade para os dois lados. Uma coluna tem a
// pt: afinidade do tipo dela; qualquer outra coisa (um valor, uma conta) não tem, o que aqui é null.
function compareAffinity(left: Affinity | null, right: Affinity | null): Affinity | null {
  const numeric = (a: Affinity | null) => a === 'INTEGER' || a === 'REAL' || a === 'NUMERIC';
  // en: A number on either side makes both numbers, when they can be.
  // pt: Um número de um dos lados torna os dois números, quando dá.
  if (numeric(left) || numeric(right)) return 'NUMERIC';
  // en: Two columns of TEXT or BLOB compare as they are.
  // pt: Duas colunas de TEXT ou BLOB se comparam como estão.
  if (left !== null && right !== null) return null;
  const one = left ?? right;
  return one === 'TEXT' ? 'TEXT' : null;
}

// en: The value a column keeps. The INTEGER PRIMARY KEY is the rowid and must be an integer.
// en: Every other column converts by its affinity; a STRICT table then checks the class.
// pt: O valor que uma coluna guarda. A INTEGER PRIMARY KEY é o rowid e precisa ser um inteiro.
// pt: Toda outra coluna converte pela afinidade; uma tabela STRICT então confere a classe.
function storeValue(table: TableInfo, position: number, value: Value): Value {
  const column = table.columns[position];
  if (column.key) {
    const rowid = applyAffinity(value, 'INTEGER');
    if (rowid !== null && !Number.isSafeInteger(rowid)) throw new SQLError('datatype mismatch');
    return rowid;
  }
  const stored = applyAffinity(value, typeAffinity(column.type, table.strict));
  if (!table.strict || stored === null) return stored;
  const type = column.type.toUpperCase();
  const kind = typeof stored === 'string' ? 'TEXT' : Number.isSafeInteger(stored) ? 'INT' : 'REAL';
  // en: An INTEGER column takes only integers; a REAL column takes integers too, as reals.
  // pt: Uma coluna INTEGER só aceita inteiros; uma REAL aceita inteiros também, como reais.
  const fits = type === 'ANY'
    || (kind === 'INT' && (type === 'INT' || type === 'INTEGER' || type === 'REAL'))
    || (kind === 'REAL' && type === 'REAL')
    || (kind === 'TEXT' && type === 'TEXT');
  if (!fits) throw new SQLError(`cannot store ${kind} value in ${type} column ${table.name}.${column.name}`);
  return stored;
}
