import { drawing, svgFigure } from './marks.mjs';

export const edits = [
  // c05-1: o produto, e o ON que apaga pares
  {
    find: '<p>Ninguém executa um join gerando o produto inteiro.',
    replace: drawing('join-product', 'O produto e o filtro', 'Cada célula é um par de linhas. O <code>CROSS JOIN</code> fica com as doze; o <code>ON</code> do <code>INNER JOIN</code> apaga as que não são verdadeiras. As linhas são inventadas, e o pedido #4 aponta para um cliente que não existe, o que a chave estrangeira da loja não deixaria acontecer.')
      + '\n\n<p>Ninguém executa um join gerando o produto inteiro.',
  },
  // c05-2: a mesma grade para todos os tipos de join
  {
    find: svgFigure('Linhas devolvidas por INNER, LEFT e FULL JOIN'),
    replace: drawing('join-grid', 'Os joins na mesma grade', 'Cada célula é um par. O <code>ON</code> apaga pares; o outer join devolve as linhas ou as colunas que ficaram vazias; o <code>EXISTS</code> só pergunta se a linha tem alguma célula acesa.')
      + '\n\n<p>É comum ver esses joins desenhados como diagramas de Venn, e o desenho engana: ele sugere conjuntos de valores, e o join trabalha com pares de linhas. No Venn não há como a Ana sair duas vezes. Na grade, basta que a linha dela tenha duas células acesas, e nenhum outer join muda isso: ele não elimina repetidos, só devolve quem ficou sem par.</p>',
  },
  // c05-4: "natural" uma seção depois de condenar o NATURAL JOIN
  { find: 'o join natural <code>a.gerente_id = b.gerente_id</code>', replace: 'o join mais direto, <code>a.gerente_id = b.gerente_id</code>,' },
  // c05-5: a explosão de linhas, com três pedidos de pesos diferentes
  {
    find: svgFigure('Fan-out: um pagamento repetido por item'),
    replace: drawing('join-fan-out', 'O pagamento repetido por item', 'Dois filhos do mesmo pai, juntos, repetem o pagamento uma vez por item. A soma infla e a média pende para os pedidos grandes. Agregue cada filho antes de juntar. Os três pedidos são da Ana.'),
  },
  {
    find: 'No banco loja, 72 valores aparecem em mais de um pagamento.',
    replace: 'No banco loja, 72 valores aparecem em mais de um pagamento. Como alguns se repetem três vezes ou mais, são 79 linhas a mais, as que o <code>DISTINCT</code> descarta no exemplo abaixo.',
  },
  // c05-6: a armadilha do NOT IN está no capítulo 1; aqui fica o que ela faz com o plano
  {
    find: 'um cliente com 10 pedidos aparece uma vez.</p>',
    replace: 'um cliente com 10 pedidos aparece uma vez. Na grade da seção 2, escolha <code>EXISTS</code> e <code>NOT EXISTS</code> para ver a pergunta feita linha por linha.</p>',
  },
  {
    find: `<h3>NOT IN e o NULL: a armadilha com dados reais</h3>
<p>A pergunta: quais clientes <strong>nunca indicaram ninguém</strong>? A coluna <code>indicado_por</code> lista quem indicou cada cliente, e é nula para quem chegou sozinho. Veja as três respostas:</p>

<div class="x-example" id="c05-x34" data-mode="rollback" data-autorun="1"><div class="x-title">NOT IN devolve zero linhas</div><pre class="x-src">SELECT 'NOT IN' AS forma, count(*) AS clientes
FROM clientes WHERE id NOT IN (SELECT indicado_por FROM clientes)
UNION ALL
SELECT 'NOT EXISTS', count(*)
FROM clientes c WHERE NOT EXISTS (SELECT 1 FROM clientes x WHERE x.indicado_por = c.id)
UNION ALL
SELECT 'NOT IN sem NULL', count(*)
FROM clientes WHERE id NOT IN (SELECT indicado_por FROM clientes WHERE indicado_por IS NOT NULL);</pre></div>

<p>O <code>NOT IN</code> devolve zero. O motivo é a lógica de três valores: <code>x NOT IN (1, 2, NULL)</code> é <code>x &lt;&gt; 1 AND x &lt;&gt; 2 AND x &lt;&gt; NULL</code>. A última comparação é sempre <code>NULL</code>, então a conjunção inteira nunca é <code>TRUE</code>: no melhor caso é <code>NULL</code>, e o <code>WHERE</code> descarta. Basta <strong>um</strong> <code>NULL</code> na subconsulta para o <code>NOT IN</code> não devolver nada.</p>

<div class="x-example" id="c05-x35" data-mode="rollback"><div class="x-title">A tabela-verdade do NOT IN</div><pre class="x-src">SELECT 3 NOT IN (1, 2)        AS sem_null,
       3 NOT IN (1, 2, NULL)  AS com_null,
       1 NOT IN (1, 2, NULL)  AS presente_com_null,
       3 IN (1, 2, NULL)      AS in_com_null;</pre></div>

<p>Repare que o <code>IN</code> positivo não tem o problema na prática (<code>NULL</code> e <code>FALSE</code> são ambos descartados pelo <code>WHERE</code>), só o <code>NOT IN</code>. E o bug é traiçoeiro porque depende dos dados: a consulta funciona por meses, até alguém inserir a primeira linha com a coluna nula.</p>`,
    replace: `<h3>NOT IN não é um anti-join</h3>
<p>O capítulo 1 mostrou a armadilha (seção 8): basta um <code>NULL</code> na subconsulta para <code>x NOT IN (…)</code> nunca ser verdadeiro, e a consulta não devolve nada. O anti-join faz outra pergunta, “há algum par?”, e para ela um <code>NULL</code> do lado de dentro é só uma linha que não casa com ninguém.</p>`,
  },
  {
    find: 'Há também um custo de desempenho. Como a semântica do <code>NOT IN</code> com nulos é diferente da de um anti-join, o planner não pode convertê-lo em <code>Anti Join</code>.',
    replace: 'A diferença aparece também no desempenho. Como as duas perguntas podem ter respostas diferentes, o planner não troca uma pela outra, e o <code>NOT IN</code> não chega a um <code>Anti Join</code>.',
  },
  {
    find: 'SELECT * FROM contas_g c WHERE NOT EXISTS (SELECT 1 FROM eventos_g e WHERE e.conta_id = c.id);</pre></div>\n\n<div class="x-example" id="c05-x37"',
    replace: 'SELECT * FROM contas_g c WHERE NOT EXISTS (SELECT 1 FROM eventos_g e WHERE e.conta_id = c.id);</pre></div>\n\n<p>Nestas tabelas nem haveria <code>NULL</code>: <code>id</code> é chave primária e <code>conta_id</code> é <code>NOT NULL</code>, então as duas consultas têm sempre a mesma resposta. O PostgreSQL 18 não usa esse fato, e o <code>NOT IN</code> continua sendo um filtro.</p>\n\n<div class="x-example" id="c05-x37"',
  },
  // c05-8: a subconsulta refeita para cada linha de fora
  {
    find: 'por <code>CROSS JOIN LATERAL</code> (sem o <code>ON</code>) e eles somem.</p>\n',
    replace: 'por <code>CROSS JOIN LATERAL</code> (sem o <code>ON</code>) e eles somem. Acompanhe três clientes, com os dois pedidos mais recentes de cada um:</p>\n\n'
      + drawing('lateral-per-row', 'Uma execução por linha de fora', 'Para cada linha de fora, a subconsulta roda de novo com o valor dela. Sem linhas dentro, o <code>CROSS JOIN</code> perde o cliente; o <code>LEFT</code> o devolve com <code>NULL</code>.') + '\n',
  },
  // c05-10: os três algoritmos rodando
  {
    find: '<td>Só igualdades (com operador mergejoinable).</td></tr>\n</tbody>\n</table>\n',
    replace: '<td>Só igualdades (com operador mergejoinable).</td></tr>\n</tbody>\n</table>\n\n'
      + drawing('join-algorithms', 'Os três algoritmos, passo a passo', 'Os três dão os mesmos pares. O Nested Loop repete o lado de dentro, o Hash Join lê cada lado uma vez, o Merge Join desce as duas listas ordenadas. Os dados são de brinquedo: cinco contas e oito eventos.')
      + '\n\n<p>Experimente deixar uma conta só do lado de fora. O Nested Loop com índice lê dois eventos, e os outros algoritmos continuam lendo os oito. Com as cinco contas ele também lê oito, mas saltando de um ponto a outro do arquivo, enquanto o Hash Join os lê em ordem, de uma vez. É essa troca que o planner calcula, e por isso a estimativa de linhas do lado de fora decide tanto.</p>\n',
  },
  {
    find: `do <code>LEFT + INNER</code> da seção anterior`,
    replace: `do <code>LEFT + INNER</code> da seção 2`,
  },
  {
    find: `escrita de forma que o plano use um <strong>Hash Anti Join</strong> em vez do filtro com SubPlan.`,
    replace: `escrita de forma que o plano use um <strong>anti-join</strong> em vez do filtro com SubPlan.`,
  },
  {
    find: `e procura um <code>Hash Anti Join</code> (no formato JSON, o anti-join é um nó <code>Hash Join</code> com <code>"Join Type": "Anti"</code>; o verificador junta os dois campos).`,
    replace: `e procura um <code>Anti Join</code>: <code>Hash Anti Join</code> ou <code>Hash Right Anti Join</code>, o mesmo join com os lados trocados (no formato JSON, é um nó <code>Hash Join</code> com <code>"Join Type": "Anti"</code> ou <code>"Right Anti"</code>; o verificador junta os dois campos).`,
  },
  {
    find: `então o <code>Hash Anti Join</code> aparece em quem consulta <code>contas_sem_evento</code>.`,
    replace: `então o anti-join aparece em quem consulta <code>contas_sem_evento</code>. O planner escolhe pela estimativa de custo qual das tabelas vai para a tabela de hash: com <code>eventos_g</code> nela, o nó se chama <code>Hash Anti Join</code>; com <code>contas_g</code>, <code>Hash Right Anti Join</code>. Aqui os dois custam quase o mesmo, e as linhas são as mesmas.`,
  },
];
