import { drawing } from './marks.mjs';

export const edits = [
  // c10-1 e c10-5: ler uma chave só é barato enquanto o documento cabe na linha
  {
    find: 'um cabeçalho com offsets que permite achar uma chave ou um elemento sem ler o documento inteiro. O preço é a fidelidade ao texto original.</p>',
    replace: 'um cabeçalho com offsets que permite achar uma chave ou um elemento sem percorrer o documento inteiro. O preço é a fidelidade ao texto original.</p>\n<p>Esse atalho vale enquanto o documento cabe na linha. Acima de uns 2 KB ele é comprimido e pode ir morar fora dela, no TOAST (capítulo 22). Aí, ler uma chave traz e descomprime o documento todo. A seção 5 mede a diferença.</p>',
  },
  {
    find: '  <li><strong>O volume é grande e os documentos são homogêneos.</strong>',
    replace: '  <li><strong>O documento é grande e o filtro olha um campo pequeno.</strong> Fora da linha, uma chave custa o documento inteiro. Numa tabela com 2.000 documentos de 17 KB, filtrar por uma coluna <code>tipo</code> leu 15 páginas. Filtrar por <code>doc -&gt;&gt; \'tipo\'</code> leu 9.255.</li>\n  <li><strong>O volume é grande e os documentos são homogêneos.</strong>',
  },

  // c10-5: o que é um índice, quatro capítulos antes de os índices serem explicados, e o GIN desenhado
  {
    find: '<p>Um B-tree indexa um valor por linha. Um índice <strong>GIN</strong>',
    replace: '<p>Um índice é uma estrutura à parte que leva de um valor às linhas que o têm, sem percorrer a tabela. O tipo padrão, o <strong>B-tree</strong>, guarda os valores em ordem, e por isso atende igualdade, faixa e ordenação. O capítulo 14 abre os dois tipos por dentro; aqui basta saber que pergunta cada um responde.</p>\n<p>Um B-tree indexa um valor por linha. Um índice <strong>GIN</strong>',
  },
  {
    find: '<p>A tabela <code>eventos</code> do <code>setup</code> tem 24 mil documentos',
    replace: `${drawing('inverted-index', 'Uma lista por item', 'O índice guarda, para cada item, a lista de documentos que o contêm. A busca cruza as listas; o que o índice não sabe distinguir, o recheck descarta. São os seis primeiros documentos de `eventos`, sem os campos `usuario` e `app`, e um sétimo inventado.'.replace(/`([^`]+)`/g, '<code>$1</code>'))}
<p>A tabela <code>eventos</code> do <code>setup</code> tem 24 mil documentos`,
  },
  {
    find: 'com <code>jsonb_ops</code>, chave e valor que casam em lugares diferentes do documento).</p>',
    replace: 'com <code>jsonb_ops</code>, chave e valor que casam em lugares diferentes do documento, como o 7 da figura).</p>\n<p>O preço do GIN aparece na escrita: cada documento novo entra em várias listas. Para não pagar tudo em cada <code>INSERT</code>, o servidor acumula as entradas numa lista pendente e as incorpora depois; o capítulo 14 mostra o que isso custa às consultas.</p>',
  },
  // Um índice parcial, ou um que cubra a consulta, também resolve: o nome do nó muda, e a resposta vale
  { find: 'id="c10-e14" data-check="plan" data-level="2" data-expect="Bitmap Index Scan"', replace: 'id="c10-e14" data-check="plan" data-level="2" data-expect="Index"' },
  { find: 'id="c10-e18" data-check="plan" data-level="2" data-expect="Bitmap Index Scan"', replace: 'id="c10-e18" data-check="plan" data-level="2" data-expect="Index"' },
  { find: 'id="c10-e20" data-check="plan" data-level="2" data-expect="Bitmap Index Scan"', replace: 'id="c10-e20" data-check="plan" data-level="2" data-expect="Index"' },
  { find: 'id="c10-e10" data-check="plan" data-level="2" data-expect="Bitmap Index Scan"', replace: 'id="c10-e10" data-check="plan" data-level="2" data-expect="Index"' },
  { find: '<span class="x-ex-title">Itens caros com jsonpath</span>', replace: '<span class="x-ex-title">Armazenamento com jsonpath</span>' },

  // c10-7: o mesmo funil para o documento e para a busca
  {
    find: '<div class="x-example" id="c10-x36"',
    replace: `${drawing('text-search-pipeline', 'O mesmo funil para os dois lados', 'Documento e consulta passam pelo mesmo funil. O que se compara é o que sai dele.')}
<div class="x-example" id="c10-x36"`,
  },

  // c10-8: a fração de quê
  {
    find: 'em trigramas e mede a similaridade entre dois textos pela fração de trigramas em comum.</p>',
    replace: 'em trigramas. A similaridade entre dois textos é a quantidade de trigramas em comum dividida pela de trigramas diferentes que aparecem em algum dos dois.</p>',
  },
  {
    find: '<div class="x-example" id="c10-x44"',
    replace: `${drawing('trigram-overlap', 'Os trigramas de duas palavras', 'A semelhança é o que as duas têm em comum dividido por tudo o que aparece em alguma delas. O ␣ é um espaço.')}
<div class="x-example" id="c10-x44"`,
  },
  {
    find: 'com o dicionário explícito, ou uma coluna gerada com o nome normalizado.</p>',
    replace: 'com o dicionário explícito. A mesma função serve a uma coluna gerada com o nome normalizado, desde que ela seja <code>STORED</code> (seção 10).</p>',
  },

  // c10-9: a reserva na mão do leitor
  {
    find: '<h3>Horários livres com multirange</h3>',
    replace: `${drawing('range-exclusion', 'Arraste uma reserva', 'Dois períodos conflitam quando têm um instante em comum. Com o fim aberto, um termina onde o outro começa e não há conflito. As reservas são as das salas 1 e 2 no dia 10/03/2025.')}
<h3>Horários livres com multirange</h3>`,
  },

  // c10-10: a restrição que só a virtual tem
  {
    find: '  <li>Não pode referenciar outra coluna gerada nem fazer parte da chave de partição.</li>',
    replace: '  <li>Não pode referenciar outra coluna gerada nem fazer parte da chave de partição.</li>\n  <li>Se a coluna é virtual, não pode usar função nem tipo criados por você (<code>0A000</code> no PostgreSQL 18). Para isso, declare <code>STORED</code>.</li>',
  },
  {
    find: `(veja a última seção)`,
    replace: `(veja a seção 10)`,
  },
  {
    find: `É o fan-out do capítulo de joins.`,
    replace: `É o fan-out do <a href="#c05-5">capítulo 5</a>.`,
  },
];
