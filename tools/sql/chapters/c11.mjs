import { drawing, svgFigure } from './marks.mjs';

export const edits = [
  // c11-2: o diagrama parado das dependências vira o fecho, que o leitor acende
  { find: svgFigure('Diagrama de dependências funcionais do planilhão'), replace: '' },
  {
    find: 'Troque o início por <code>ARRAY[\'pedido_id\',\'sku\']</code> e rode de novo: o fecho tem os 12 atributos.</p>',
    replace: `Troque o início por <code>ARRAY['pedido_id','sku']</code> e rode de novo: o fecho tem os 12 atributos.</p>
${drawing('attribute-closure', 'O fecho, uma dependência por vez', 'Comece com um conjunto e acrescente tudo o que ele determina, até nada mudar. Se acenderem todos, é uma superchave.')}`,
  },

  // c11-4: o planilhão cortado, e um exercício que agora se corrige
  {
    find: 'Olhe o diagrama da seção anterior: <code>data_pedido</code>',
    replace: 'Comece por <code>pedido_id, sku</code> na figura da seção 2 e vá até o fim: <code>data_pedido</code>',
  },
  {
    find: '<p>Releia as anomalias da primeira seção contra este esquema.',
    replace: `${drawing('planilhao-decomposition', 'O planilhão em quatro tabelas', 'Cada corte leva um grupo de colunas para junto da chave que o determina. As cópias somem, e o join refaz as linhas de antes. São cinco linhas do planilhão, sem a categoria e a UF.')}
<p>Releia as anomalias da primeira seção contra este esquema.`,
  },
  {
    find: '<div class="x-ex" id="c11-e8" data-check="none" data-level="1">',
    replace: '<div class="x-ex" id="c11-e8" data-check="result" data-level="1">',
  },
  {
    find: '<p>Para cada atributo não chave do <code>planilhao</code>, diga se ele depende da chave inteira, de parte dela (qual parte) ou transitivamente (através de qual atributo). Depois diga em que tabela do esquema normalizado ele foi parar.</p></div><pre class="x-starter" hidden></pre><template class="x-hints"></template>',
    replace: `<p>Diga como cada atributo não chave do <code>planilhao</code> depende da chave <code>(pedido_id, sku)</code>. Troque cada <code>'?'</code> por <code>total</code> (da chave inteira), <code>parcial</code> (só de uma parte dela) ou <code>transitiva</code> (através de outro atributo que não é chave). Se for parcial e transitiva ao mesmo tempo, responda <code>transitiva</code>.</p></div><pre class="x-starter" hidden>SELECT * FROM (VALUES
  ('data_pedido',    '?'),
  ('cliente_email',  '?'),
  ('cliente_nome',   '?'),
  ('cliente_cidade', '?'),
  ('cliente_uf',     '?'),
  ('produto_nome',   '?'),
  ('categoria',      '?'),
  ('preco_tabela',   '?'),
  ('quantidade',     '?'),
  ('preco_unitario', '?')
) AS t(atributo, tipo);</pre><template class="x-hints"><div class="x-hint">Para cada atributo, procure a dependência que o tem do lado direito. O lado esquerdo dela é a chave inteira, uma parte da chave, ou outra coisa?</div><div class="x-hint">O nome do cliente vem do email. O email não faz parte da chave.</div></template>`,
  },
  {
    find: `SELECT 'quantidade, preco_unitario' AS atributos, 'chave inteira (pedido_id, sku)' AS dependencia, 'itens_n' AS destino
UNION ALL SELECT 'data_pedido, cliente_email', 'parcial: pedido_id', 'pedidos_n'
UNION ALL SELECT 'produto_nome, categoria, preco_tabela', 'parcial: sku', 'produtos_n'
UNION ALL SELECT 'cliente_nome, cliente_cidade, cliente_uf', 'transitiva: pedido_id -&gt; cliente_email', 'clientes_n';</pre><template class="x-explain"><p>Repare que os atributos`,
    replace: `SELECT * FROM (VALUES
  ('data_pedido',    'parcial'),
  ('cliente_email',  'parcial'),
  ('cliente_nome',   'transitiva'),
  ('cliente_cidade', 'transitiva'),
  ('cliente_uf',     'transitiva'),
  ('produto_nome',   'parcial'),
  ('categoria',      'parcial'),
  ('preco_tabela',   'parcial'),
  ('quantidade',     'total'),
  ('preco_unitario', 'total')
) AS t(atributo, tipo);</pre><template class="x-explain"><p>A resposta já diz em que tabela cada um vai parar. Os totais ficam em <code>itens_n</code>. Os parciais vão para a tabela da parte de que dependem: <code>pedidos_n</code> ou <code>produtos_n</code>. Os transitivos vão para <code>clientes_n</code>, a tabela do atributo que fica no meio.</p><p>Repare que os atributos`,
  },

  // c11-5: o corte errado ao lado do certo, Heath com a força certa, e o caminho das dependências às tabelas
  {
    find: 'toda DF da tabela original pode ser garantida olhando cada parte isoladamente (com uma chave ou <code>UNIQUE</code>), sem precisar de join.</li>',
    replace: 'toda DF da tabela original continua garantida pelas constraints de cada parte (uma chave ou um <code>UNIQUE</code>), sem precisar de join.</li>',
  },
  {
    find: svgFigure('Join por atributo que não é chave gera tuplas espúrias'),
    replace: drawing('spurious-join', 'Onde cortar', 'Cortar por uma coluna que não é chave faz o join inventar pares. Cortar pela chave devolve as mesmas linhas.'),
  },
  {
    find: '<strong>os atributos em comum precisam ser superchave de pelo menos uma das partes</strong>. Formalmente,',
    replace: '<strong>basta que os atributos em comum sejam superchave de uma das partes</strong>. Se tudo o que você sabe sobre a tabela são dependências funcionais, essa também é a única garantia possível; a 4FN, na próxima seção, mostra outra. Formalmente,',
  },
  {
    find: 'e a regra “toda junção passa por uma chave” é o que você aplica no desenho.</p>',
    replace: 'e a regra “toda junção passa por uma chave” é o que você aplica no desenho enquanto as regras forem dependências funcionais.</p>',
  },
  {
    find: 'A decomposição preserva dependências se cada DF original pode ser verificada dentro de uma única tabela resultante. No nosso esquema normalizado,',
    replace: 'A decomposição preserva dependências se as que cada tabela garante sozinha implicam todas as originais. Uma DF não precisa caber numa tabela só: <code>pedido_id → cliente_nome</code> não cabe em nenhuma das quatro e está garantida, porque <code>pedidos_n</code> garante o email e <code>clientes_n</code>, o nome. No nosso esquema normalizado,',
  },
  {
    find: '<div class="x-ex" id="c11-e11"',
    replace: `<h3>Das dependências às tabelas</h3>
<p>Até aqui você conferiu decomposições prontas. O <em>algoritmo de síntese</em>, de Bernstein, faz o caminho contrário: recebe as dependências e devolve as tabelas. São quatro passos, aqui com as quatro dependências do planilhão.</p>
<ol>
<li><strong>Ache a chave.</strong> Um atributo que nunca aparece do lado direito de uma dependência está em toda chave. São <code>pedido_id</code> e <code>sku</code>. O fecho dos dois tem os 12 atributos, então <code>(pedido_id, sku)</code> é a única chave candidata.</li>
<li><strong>Enxugue.</strong> Tire a dependência que as outras já implicam: se alguém tivesse declarado <code>pedido_id → cliente_nome</code>, ela sairia, porque o email já leva ao nome. Tire também o atributo que sobra do lado esquerdo, como o <code>sku</code> de <code>(pedido_id, sku) → data_pedido</code>.</li>
<li><strong>Faça uma tabela por determinante</strong>, com ele e tudo o que ele determina. O determinante é a chave. De <code>pedido_id</code>, <code>cliente_email</code>, <code>sku</code> e <code>(pedido_id, sku)</code> saem as quatro tabelas <code>_n</code>.</li>
<li><strong>Procure a chave da original.</strong> Se nenhuma tabela a contém, crie mais uma, só com ela. Aqui <code>itens_n</code> já contém.</li>
</ol>
<p>O resultado está sempre na 3FN. O passo 3 preserva as dependências: cada uma que sobrou virou a chave de uma tabela. O passo 4 garante que o join não perde nada: sem uma tabela com a chave da original, ninguém guardaria quais produtos foram em quais pedidos.</p>

<div class="x-ex" id="c11-e11"`,
  },
  {
    find: `</section>
<section class="sec" id="c11-6">`,
    replace: `
<div class="x-ex" id="c11-e21" data-check="script" data-level="2" data-ordered="1"><div class="x-ex-head"><span class="x-ex-num"></span><span class="x-ex-title">Das regras às tabelas</span><span class="x-level" data-level="2" title="Dificuldade 2 de 3"></span></div><div class="x-task"><p>Uma escola guarda tudo em <code>matriculas</code>, com a chave <code>(aluno, disciplina)</code>. As regras são três: cada disciplina tem um professor (<code>disciplina → professor</code>), cada professor usa uma sala (<code>professor → sala</code>), e a nota é do aluno na disciplina (<code>aluno, disciplina → nota</code>).</p><p>Aplique os quatro passos da síntese. Mantenha o começo do script, crie as tabelas <code>professores</code>, <code>disciplinas</code> e <code>notas</code>, com os mesmos nomes de coluna, chaves primárias e chaves estrangeiras, e carregue-as a partir de <code>matriculas</code>.</p></div><pre class="x-starter" hidden>CREATE TABLE matriculas (
  aluno text, disciplina text, professor text NOT NULL, sala text NOT NULL, nota numeric(3,1) NOT NULL,
  PRIMARY KEY (aluno, disciplina)
);
INSERT INTO matriculas VALUES
  ('Ana',   'Banco de dados', 'Olga',  'B12', 9.0),
  ('Ana',   'Redes',          'Paulo', 'A03', 7.5),
  ('Bruno', 'Banco de dados', 'Olga',  'B12', 6.0),
  ('Bruno', 'Compiladores',   'Olga',  'B12', 8.0),
  ('Carla', 'Redes',          'Paulo', 'A03', 9.5);

</pre><template class="x-hints"><div class="x-hint">Um determinante, uma tabela: <code>professor</code>, <code>disciplina</code> e <code>(aluno, disciplina)</code>.</div><div class="x-hint">A sala não vai para <code>disciplinas</code>. Ela depende do professor, e a disciplina só chega a ela através dele.</div><div class="x-hint">Crie e carregue primeiro as tabelas que são referenciadas: <code>professores</code>, depois <code>disciplinas</code>, depois <code>notas</code>.</div></template><pre class="x-solution" hidden>CREATE TABLE matriculas (
  aluno text, disciplina text, professor text NOT NULL, sala text NOT NULL, nota numeric(3,1) NOT NULL,
  PRIMARY KEY (aluno, disciplina)
);
INSERT INTO matriculas VALUES
  ('Ana',   'Banco de dados', 'Olga',  'B12', 9.0),
  ('Ana',   'Redes',          'Paulo', 'A03', 7.5),
  ('Bruno', 'Banco de dados', 'Olga',  'B12', 6.0),
  ('Bruno', 'Compiladores',   'Olga',  'B12', 8.0),
  ('Carla', 'Redes',          'Paulo', 'A03', 9.5);

CREATE TABLE professores (
  professor text PRIMARY KEY,
  sala      text NOT NULL
);
CREATE TABLE disciplinas (
  disciplina text PRIMARY KEY,
  professor  text NOT NULL REFERENCES professores
);
CREATE TABLE notas (
  aluno      text,
  disciplina text REFERENCES disciplinas,
  nota       numeric(3,1) NOT NULL,
  PRIMARY KEY (aluno, disciplina)
);
INSERT INTO professores SELECT DISTINCT professor, sala FROM matriculas;
INSERT INTO disciplinas SELECT DISTINCT disciplina, professor FROM matriculas;
INSERT INTO notas       SELECT aluno, disciplina, nota FROM matriculas;</pre><pre class="x-verify" hidden>WITH volta AS (
  SELECT n.aluno, d.disciplina, p.professor, p.sala, n.nota
  FROM notas n JOIN disciplinas d ON d.disciplina = n.disciplina JOIN professores p ON p.professor = d.professor
), original AS (SELECT aluno, disciplina, professor, sala, nota FROM matriculas)
SELECT (SELECT count(*) FROM professores) AS professores,
       (SELECT count(*) FROM disciplinas) AS disciplinas,
       (SELECT count(*) FROM notas)       AS notas,
       (SELECT count(*) FROM (TABLE original EXCEPT ALL TABLE volta) x) AS faltando,
       (SELECT count(*) FROM (TABLE volta EXCEPT ALL TABLE original) x) AS sobrando;</pre><template class="x-explain"><p>A chave é <code>(aluno, disciplina)</code>, porque os dois nunca aparecem do lado direito e o fecho deles alcança tudo. Nada sobra no passo 2. Os três determinantes viram as três tabelas, e <code>notas</code> já contém a chave da original, então o passo 4 não cria nada.</p><p>A sala é o ponto do exercício. Guardada em <code>disciplinas</code>, ela se repetiria em Banco de dados e em Compiladores, as duas da Olga, e a tabela pararia na 2FN.</p></template></div>
</section>
<section class="sec" id="c11-6">`,
  },

  // c11-6: as duas regras e os três esquemas
  {
    find: '<div class="x-quiz" id="c11-q2">',
    replace: `${drawing('bcnf-tradeoff', 'Duas regras, três esquemas', 'A 3FN garante uma regra, a BCNF garante a outra. A coluna repetida, presa por uma FK composta, garante as duas. As colunas em destaque são a chave primária.')}
<div class="x-quiz" id="c11-q2">`,
  },
  {
    find: '<li>Decomposição sem perda (Heath): o atributo comum é chave de uma das partes.',
    replace: '<li>Decomposição sem perda (Heath): basta o atributo comum ser chave de uma das partes. Síntese: ache a chave, enxugue as dependências, faça uma tabela por determinante e confira se alguma contém a chave da original.',
  },
  {
    find: `(o capítulo de antipatterns volta nisso)`,
    replace: `(o <a href="#c13-1">capítulo 13</a> volta nisso)`,
  },
  {
    find: `O capítulo de padrões de modelagem compara`,
    replace: `O <a href="#c12-5">capítulo 12</a> compara`,
  },
  {
    find: `(veja o capítulo de padrões de modelagem)`,
    replace: `(veja o <a href="#c12-11">capítulo 12</a>)`,
  },
  {
    find: `reaparece no capítulo de padrões de modelagem, para`,
    replace: `reaparece no <a href="#c12-8">capítulo 12</a>, para`,
  },
  {
    find: `<code>GENERATED ALWAYS AS (expr)</code>. No PostgreSQL 18 há dois sabores. <code>VIRTUAL</code> (o padrão a partir do 18) calcula na leitura e não ocupa espaço. <code>STORED</code> calcula na escrita e grava no disco, e é o único que pode ser indexado.`,
    replace: `<code>GENERATED ALWAYS AS (expr)</code>, nos dois sabores do <a href="#c10-10">capítulo 10</a>. <code>VIRTUAL</code> calcula na leitura; <code>STORED</code> grava no disco, e é o único que pode ser indexado.`,
  },
  {
    find: `SELECT 'depois do refresh', * FROM vendas_por_categoria`,
    replace: `SELECT 'depois do refresh' AS momento, * FROM vendas_por_categoria`,
  },
];
