// Capítulo 32, o mundo analítico: a venda cancelada que sobrava no fato, o divisor da média móvel e dois
// sketches que se juntam.
import { drawing, exercise, svgFigure } from './marks.mjs';

export const edits = [
  {
    find: `ORDER BY c.regiao NULLS LAST, p.faixa_preco NULLS LAST;</pre></div>`,
    replace: `ORDER BY c.regiao NULLS LAST, p.faixa_preco NULLS LAST;</pre></div>
<p>Procure na saída as duas linhas <code>NULL | 200 a 1000</code>, uma com 203 itens e outra com 6. É a mesma confusão do exemplo anterior. A primeira é o subtotal da faixa em todas as regiões, e a segunda são as vendas de clientes sem região. Só <code>grouping(c.regiao)</code> diz qual é qual.</p>`,
  },
  {
    find: `<div class="x-title">RANGE com intervalo: robusto a meses sem venda</div>`,
    replace: `<div class="x-title">RANGE com intervalo: os meses certos entram na janela</div>`,
  },
  {
    find: `<div class="x-example" id="c32-x20"`,
    replace: `<p>Maio não existe em <code>mensal</code>. Na linha de junho, <code>ROWS</code> pega três linhas, e a primeira é março: a janela cobre quatro meses. <code>RANGE</code> pega o intervalo certo, de abril a junho, mas só acha duas linhas. As duas distorcem a média. Com <code>avg</code>, junho daria 79.123,09 com <code>ROWS</code> e 80.550,64 com <code>RANGE</code>, que divide por dois. Se maio não vendeu nada, a média de três meses é 53.700,42, e para chegar nela maio precisa existir valendo zero: <code>LEFT JOIN</code> a partir da <code>dim_data</code> e <code>coalesce(receita, 0)</code>.</p>
<div class="x-example" id="c32-x20"`,
  },
  {
    find: `WHERE p.status &lt;&gt; 'cancelado'
{% if is_incremental() %}
  -- só o que mudou desde a última carga (o "watermark")
  AND p.atualizado_em &gt; (SELECT max(atualizado_em) FROM {{ this }})
{% endif %}`,
    replace: `{% if is_incremental() %}
-- só o que mudou desde a última carga (o "watermark")
WHERE p.atualizado_em &gt; (SELECT max(atualizado_em) FROM {{ this }})
{% endif %}
-- os cancelados entram também, com o status: é assim que o merge alcança o que já foi carregado

-- models/marts/vendas_validas.sql: os relatórios leem daqui
SELECT * FROM {{ ref('fato_vendas') }} WHERE status &lt;&gt; 'cancelado'`,
  },
  {
    find: `<h3>Carga incremental no PostgreSQL, à mão</h3>`,
    replace: `<p>A versão que vem à cabeça filtra os cancelados no próprio modelo, e perde dinheiro de um jeito difícil de ver. Um pedido entra no fato pago e é cancelado na semana seguinte. Ele mudou, então passa pelo <em>watermark</em>, mas o filtro o barra, o <code>merge</code> não fica sabendo, e a linha antiga continua lá. No banco deste capítulo, cancelar o pedido 189 depois da carga deixaria o fato com 573 itens e R$ 892.861,55, quando o certo são 571 e R$ 887.302,84. Toda carga incremental tem de levar também a notícia do que deixou de valer.</p>
${exercise({
  id: 'c32-e23',
  title: 'O pedido cancelado depois da carga',
  level: 2,
  check: 'script',
  task: `<p><code>fato_vendas</code> foi carregada só com pedidos não cancelados. Depois da carga, o pedido 189 foi cancelado na origem, e o código inicial faz isso: mantenha essa linha. Escreva o comando que leva o cancelamento ao fato, para ele ficar igual ao que uma carga completa daria hoje. Ele tem de servir para qualquer pedido cancelado, não só para esse.</p>`,
  starter: `UPDATE pedidos SET status = 'cancelado' WHERE id = 189;
-- leve o cancelamento a fato_vendas`,
  hints: [
    `O fato guarda <code>pedido_id</code>. O status de agora está em <code>pedidos</code>.`,
    `Um <code>DELETE … USING pedidos</code>, ou um <code>MERGE</code> com <code>WHEN MATCHED AND p.status = 'cancelado' THEN DELETE</code>.`,
  ],
  solution: `UPDATE pedidos SET status = 'cancelado' WHERE id = 189;

MERGE INTO fato_vendas f
USING pedidos p ON p.id = f.pedido_id
WHEN MATCHED AND p.status = 'cancelado' THEN DELETE;`,
  verify: `SELECT count(*) AS itens, sum(receita) AS receita,
       count(*) FILTER (WHERE pedido_id = 189) AS do_189
FROM fato_vendas;`,
  explain: `<p>Sobram 571 itens e R$ 887.302,84. Atualizar só a coluna <code>status</code> do fato também seria uma saída, desde que todo relatório passasse a filtrar por ela; aqui o combinado era que o fato só tem venda válida, então a linha sai. Filtrar <code>f.status = 'cancelado'</code> não apaga nada: o status do fato é uma cópia tirada no dia da carga, e continua dizendo o que o pedido era.</p>`,
})}
<h3>Carga incremental no PostgreSQL, à mão</h3>`,
  },
  {
    find: `<strong>pg_duckdb</strong> e <strong>pg_mooncake</strong> (executor e tabelas colunares do DuckDB dentro do PostgreSQL), e <strong>Hydra</strong> (armazenamento colunar). Elas mudam`,
    replace: `e <strong>pg_duckdb</strong> (o executor do DuckDB dentro do PostgreSQL). Olhe a data do último lançamento antes de escolher, porque projetos dessa área param cedo: o <code>pg_mooncake</code>, que trazia tabelas colunares, já aparece como descontinuado na documentação da Neon e não aceita instalações novas lá. Elas mudam`,
  },
  {
    find: `<code>RANGE</code> com intervalo conta tempo. Frame padrão`,
    replace: `<code>RANGE</code> com intervalo conta tempo, mas divide pelas linhas que achou; para um mês vazio valer zero, faça <code>LEFT JOIN</code> a partir da <code>dim_data</code>. Frame padrão`,
  },
  {
    find: svgFigure('Armazenamento por linha versus por coluna'),
    replace: `<p>A <a href="#c23-9">figura do capítulo 23</a> mostra a mesma tabela cortada dos dois jeitos. Ler uma linha inteira de uma vez é o que o OLTP quer, e para isso o layout por linha é melhor: tudo está numa página. Para somar uma coluna, é desperdício.</p>`,
  },
  {
    find: `<p>No setup, <code>dim_cliente</code> é tipo 2`,
    replace: `${drawing('scd-versions', 'Em que estado a venda conta',
  'Os nove pedidos do cliente 4 em 2025, e o estado que recebe a receita de cada um.')}
<p>No setup, <code>dim_cliente</code> é tipo 2`,
  },
  {
    find: `<h3>BRIN e particionamento para`,
    replace: `${drawing('distinct-sketch', 'Contar pelos menores hashes',
  'Quanto mais apertados os menores hashes, mais valores distintos existem. Dois sketches se juntam, e duas contagens não.')}
<h3>BRIN e particionamento para`,
  },
  {
    // `native.mjs` já trocou “<setup>” por “setup” na legenda.
    find: svgFigure('Star schema da loja').replace('<code>&lt;setup&gt;</code>', 'setup'),
    replace: drawing('star-walk', 'Uma pergunta percorre a estrela',
      'O fato no centro e três dimensões da loja. As quatro linhas à vista são do pedido 171. O setup tem ainda <code>fato_estoque_mensal</code>, um segundo fato, de estoque, que usa a mesma <code>dim_produto</code>.'),
  },
  {
    find: `<div class="x-ex" id="c32-e17"`,
    replace: `${exercise({
      id: 'c32-e24', title: 'Dois sketches viram um', level: 3, check: 'result',
      task: `<p>Um painel guarda um sketch por janela: os 256 menores hashes distintos de <code>sessao_id</code>, calculados como no exemplo. Há um de março e abril (<code>ts</code> de <code>'2025-03-01'</code> a <code>'2025-05-01'</code>, sem o fim) e um de abril e maio (<code>'2025-04-01'</code> a <code>'2025-06-01'</code>). Monte os dois e, <strong>só a partir deles</strong>, estime as sessões distintas de março a maio. Devolva a coluna <code>estimativa</code>, arredondada para inteiro.</p>`,
      hints: [
        `Cada sketch é um <code>SELECT DISTINCT … ORDER BY u LIMIT 256</code>.`,
        `Os 256 menores da união estão, com certeza, entre os 512 guardados. Abril está nos dois sketches: que operador junta sem repetir?`,
        `Depois de juntar, corte de novo em 256 e aplique <code>(256 - 1) / max(u)</code>.`,
      ],
      solution: `WITH a AS (
  SELECT DISTINCT (hashint4(sessao_id)::bigint + 2147483648) / 4294967296.0 AS u
  FROM eventos WHERE ts >= '2025-03-01' AND ts < '2025-05-01'
  ORDER BY u LIMIT 256
), b AS (
  SELECT DISTINCT (hashint4(sessao_id)::bigint + 2147483648) / 4294967296.0 AS u
  FROM eventos WHERE ts >= '2025-04-01' AND ts < '2025-06-01'
  ORDER BY u LIMIT 256
), juntos AS (
  SELECT u FROM a UNION SELECT u FROM b ORDER BY u LIMIT 256
)
SELECT round((256 - 1) / max(u)) AS estimativa FROM juntos;`,
      explain: `<p>Dá 8.540, e o exato é 7.794: um erro de 9,6%, uma vez e meia o típico para k = 256. Somar as duas estimativas daria 10.869, porque abril entraria duas vezes, e nenhuma conta sobre dois números diria quanto descontar. O sketch da união é <strong>idêntico</strong> ao que você teria calculado lendo os três meses, porque o menor hash de um conjunto é o menor entre os menores das partes. É isso que permite guardar um sketch por dia e responder por qualquer período.</p>`,
    })}
<div class="x-ex" id="c32-e17"`,
  },
  {
    find: `<code>ROLLUP</code> e <code>CUBE</code> são atalhos para conjuntos comuns:</p>`,
    replace: `<code>ROLLUP</code> e <code>CUBE</code> são atalhos para conjuntos comuns, que a <a href="#c06-4">figura do capítulo 6</a> pinta nas margens de uma tabela:</p>`,
  },
  {
    find: `permite que vários motores leiam e escrevam a mesma tabela em object storage barato.</p>`,
    replace: `permite que vários motores leiam e escrevam a mesma tabela em object storage barato.</p>
${drawing('snapshot-pointer', 'Uma tabela que é uma lista de arquivos', 'Os arquivos nunca mudam. Confirmar é mover um ponteiro.')}`,
  },
  {
    find: `como no capítulo de constraints)`,
    replace: `como no <a href="#c02-9">capítulo 2</a>)`,
  },
  {
    find: `(veja o capítulo de tipos de índice)`,
    replace: `(veja o <a href="#c14-8">capítulo 14</a>)`,
  },
  {
    find: `(capítulo de particionamento)`,
    replace: `(<a href="#c17-5">capítulo 17</a>)`,
  },
  {
    find: `então passa pelo <em>watermark</em>, mas`,
    replace: `então passa pelo <em>watermark</em>, a marca de até onde a última carga chegou, mas`,
  },
  // c32-e18: a solução era a consulta que o exercício critica
  {
    find: `SELECT tipo, count(*) * 100 AS estimativa
FROM eventos TABLESAMPLE SYSTEM (1) REPEATABLE (7)
GROUP BY tipo;`,
    replace: `-- um total por dia e tipo, que a carga de cada dia atualiza
CREATE TABLE eventos_por_dia (
  dia date, tipo text, eventos bigint NOT NULL,
  PRIMARY KEY (dia, tipo)
);
INSERT INTO eventos_por_dia
SELECT (ts AT TIME ZONE 'America/Sao_Paulo')::date, tipo, count(*)
FROM eventos
GROUP BY 1, 2;

-- o que o dashboard passa a perguntar: poucas linhas, e o número exato
SELECT tipo, sum(eventos) AS eventos
FROM eventos_por_dia
GROUP BY tipo
ORDER BY eventos DESC;`,
  },
  // c32-e18: com REPEATABLE os números não mudam a cada carregamento
  {
    find: `números mudam a cada carregamento do dashboard;`,
    replace: `sem <code>REPEATABLE</code>, os números mudam a cada carregamento do dashboard;`,
  },
];
