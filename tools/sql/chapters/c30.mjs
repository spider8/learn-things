// Capítulo 30, SQL na aplicação: o plano genérico que custa de verdade, o que o PgBouncer acompanha e as datas
// do que mudou no PostgreSQL 19.
import { drawing, example } from './marks.mjs';

export const edits = [
  {
    find: `EXPLAIN (ANALYZE, COSTS OFF, TIMING OFF, SUMMARY OFF) EXECUTE saldo(1);
SELECT generic_plans, custom_plans FROM pg_prepared_statements;
EXPLAIN (ANALYZE, COSTS OFF, TIMING OFF, SUMMARY OFF) EXECUTE saldo(1);`,
    replace: `EXPLAIN (ANALYZE, TIMING OFF, SUMMARY OFF) EXECUTE saldo(1);
SELECT generic_plans, custom_plans FROM pg_prepared_statements;
EXPLAIN (ANALYZE, TIMING OFF, SUMMARY OFF) EXECUTE saldo(1);`,
  },
  {
    find: `<p>Compare os dois <code>EXPLAIN</code>. O primeiro ainda é custom: <code>Seq Scan</code> com <code>Filter: (conta_id = 1)</code>, com o valor literal. As`,
    replace: `<p>Compare os dois <code>EXPLAIN</code>. O primeiro ainda é custom: <code>Seq Scan</code> com <code>Filter: (conta_id = 1)</code>, com o valor literal, e uma estimativa que acerta quase na mosca as 108 mil linhas. As`,
  },
  {
    find: `O <code>$1</code> no plano é a assinatura do plano genérico. Ele foi feito para uma conta "média" (poucas linhas, índice compensa) e agora lê 108 mil linhas pelo índice, em ordem aleatória de páginas. Em produção, é a query que "do nada ficou lenta" alguns minutos depois de cada deploy (cada conexão nova recomeça a contagem).</p>`,
    replace: `O <code>$1</code> no plano é a assinatura do plano genérico. A estimativa agora é <code>rows=597</code>, a mesma para qualquer conta: 120 mil linhas divididas por 201 contas.</p>
<p>Aqui o engano sai barato. O índice lê 857 páginas e o <code>Seq Scan</code>, 765, em tempos quase iguais: dentro de uma mesma conta, o índice guarda os endereços das linhas em ordem, e a leitura nunca volta a uma página anterior. O prejuízo aparece quando outro nó do plano acredita na estimativa. Ponha ao lado uma tabela de comprovantes, um por lançamento. Para 597 linhas, 597 buscas no índice dela saem mais barato do que ler a tabela inteira, e o genérico escolhe isso:</p>
${example({
  id: 'c30-x29',
  title: 'O mesmo engano, com um join em cima',
  sql: `CREATE TABLE comprovantes (lancamento_id int PRIMARY KEY, texto text NOT NULL);
INSERT INTO comprovantes SELECT g, rpad('comprovante ' || g, 400, '.') FROM generate_series(1, 120000) g;
ANALYZE comprovantes;
DEALLOCATE ALL;
PREPARE recibos(int) AS
  SELECT sum(l.valor), sum(length(c.texto))
  FROM lancamentos l JOIN comprovantes c ON c.lancamento_id = l.id
  WHERE l.conta_id = $1;
-- a conta grande é a que mais chama
EXECUTE recibos(1); EXECUTE recibos(1); EXECUTE recibos(1); EXECUTE recibos(1);
EXPLAIN (ANALYZE, COSTS OFF, TIMING OFF) EXECUTE recibos(1);   -- a quinta: ainda custom
EXPLAIN (ANALYZE, COSTS OFF, TIMING OFF) EXECUTE recibos(1);   -- a sexta: genérico`,
})}
<p>Olhe os <code>Buffers</code> da primeira linha de cada plano. O custom faz um <code>Hash Join</code> e lê as duas tabelas uma vez: 7.432 páginas. O genérico faz um <code>Nested Loop</code> com 108 mil buscas no índice de <code>comprovantes</code>, três páginas em cada uma: 324.857, 44 vezes mais. Com tudo em memória, a diferença no relógio é de umas duas vezes. Com os comprovantes no disco, cada busca pode ser uma leitura. Em produção, é a query que "do nada ficou lenta" alguns minutos depois de cada deploy (cada conexão nova recomeça a contagem).</p>`,
  },
  {
    find: `quando o mesmo parâmetro aparece em dois contextos que deduzem tipos diferentes, é <code>42P08</code>. A correção`,
    replace: `quando o mesmo parâmetro aparece em dois contextos que deduzem tipos diferentes, é <code>42P08</code>. O texto do erro pode ser igual nos dois casos, como no exemplo abaixo. O código é que separa o parâmetro que nunca teve tipo daquele que só ganhou um depois de já ter sido usado sem ele. A correção`,
  },
  {
    find: `<li><code>SET</code> (sem <code>LOCAL</code>): fica na conexão real e contamina o próximo cliente.</li>`,
    replace: `<li><code>SET</code> (sem <code>LOCAL</code>): fica na conexão real e contamina o próximo cliente. As exceções são os parâmetros que o PostgreSQL anuncia ao cliente quando mudam, porque o PgBouncer consegue acompanhá-los e repô-los: <code>TimeZone</code>, <code>DateStyle</code>, <code>client_encoding</code>, <code>application_name</code> e, desde o PgBouncer 1.26 (setembro de 2026) com PostgreSQL 18, <code>search_path</code>. <code>work_mem</code>, <code>statement_timeout</code> e <code>lock_timeout</code> não são anunciados, e vazam em qualquer versão.</li>`,
  },
  {
    find: `<p><code>SET search_path</code> sem <code>LOCAL</code> vaza entre tenants: um vazamento de dados, não só um bug. Com <code>SET LOCAL</code> dentro da transação, o valor some no <code>COMMIT</code>.`,
    replace: `<p>Até o PgBouncer 1.25, <code>SET search_path</code> sem <code>LOCAL</code> vaza entre tenants: um vazamento de dados, não só um bug. O 1.26 passou a acompanhar esse parâmetro com PostgreSQL 18, mas não aposte o isolamento na versão do pooler. Com <code>SET LOCAL</code> dentro da transação, o valor some no <code>COMMIT</code> em qualquer uma.`,
  },
  {
    find: `não enxerga a linha. Trate o resultado vazio repetindo só a busca.</p>`,
    replace: `não enxerga a linha. Trate o resultado vazio repetindo só a busca. O PostgreSQL 19 tem um comando para isso, <code>INSERT … ON CONFLICT (chave_idempotencia) DO SELECT RETURNING …</code>, que devolve a linha nova ou a que já estava lá.</p>`,
  },
  {
    find: `<li>O <code>COMMIT</code> de transações com <code>NOTIFY</code> passa por um lock global: com milhares de notificações por segundo, vira gargalo.</li>`,
    replace: `<li>O <code>COMMIT</code> de transações com <code>NOTIFY</code> passa por um lock global: com milhares de notificações por segundo, vira gargalo. E, até o PostgreSQL 18, cada uma acorda todas as sessões do banco que escutam alguma coisa, mesmo em outro canal; o 19 acorda só as do canal.</li>`,
  },
  {
    find: `Tudo o que vive na <strong>sessão</strong>, e não na transação, vaza ou some:</p>`,
    replace: `Tudo o que vive na <strong>sessão</strong>, e não na transação, vaza ou some:</p>
${drawing('pool-transaction-mode', 'O que fica na conexão que você devolveu',
  'O cliente acha que tem uma conexão. Tem uma transação; o que ele deixa na conexão fica para o próximo.')}`,
  },
  {
    find: `A API precisa responder igual nas duas, então a segunda tentativa deve buscar a cobrança existente. Uma query faz as duas coisas:</p>`,
    replace: `A API precisa responder igual nas duas, então a segunda tentativa deve buscar a cobrança existente. Uma query faz as duas coisas:</p>
${drawing('idempotent-retry', 'A resposta que se perdeu',
  'Quem perdeu a resposta não sabe se o banco gravou. A chave faz da segunda tentativa uma pergunta.')}`,
  },
  {
    find: `Atomicidade garantida pelo banco; a publicação é "pelo menos uma vez".</p>`,
    replace: `Atomicidade garantida pelo banco; a publicação é "pelo menos uma vez".</p>
${drawing('outbox-crash', 'O processo morre entre dois sistemas',
  'Dois sistemas não confirmam juntos. O outbox escreve num só, e aceita entregar duas vezes.')}`,
  },
  {
    find: `(3) cache, que só disfarça.</p>`,
    replace: `(3) cache, que só disfarça. As idas e voltas de cada forma, com a latência à escolha, estão na <a href="#c16-4">figura do capítulo 16</a>.</p>`,
  },
  {
    find: `usar o genérico quando ele não parece mais caro.`,
    replace: `usar o genérico quando ele não parece mais caro (na <a href="#c15-10">figura do capítulo 15</a>, você escolhe as cinco e vê a sexta decidir).`,
  },
  {
    find: `o mesmo pool atende 165 por segundo. Transação curta vale mais que pool grande.</p>`,
    replace: `o mesmo pool atende 165 por segundo. Transação curta vale mais que pool grande.</p>
${drawing('pool-queue', 'O que ocupa o pool', 'A conexão fica presa pelo tempo da transação inteira, inclusive o que você passa esperando os outros. A conta supõe 5 ms de banco por transação, num servidor de 16 núcleos.')}`,
  },
  {
    find: `A paginação por chave (<em>keyset</em>, ou <em>seek</em>) resolve`,
    replace: `A paginação por chave (<em>keyset</em>, medida no <a href="#c16-5">capítulo 16</a>) resolve`,
  },
  // c30-e14: a solução preenchia o passado com 'web', o dado errado que a explicação critica
  {
    find: `-- job: backfill em lotes dos pedidos antigos (canal = 'web')`,
    replace: `-- job: backfill em lotes dos pedidos antigos: o canal que dá para saber (pelos logs, por exemplo),
--      e 'desconhecido' no resto`,
  },
  // c30-e14: o CHECK aceita o valor do backfill
  {
    find: `(opcional) CHECK (canal IN ('web','app','api')) NOT VALID + VALIDATE`,
    replace: `(opcional) CHECK (canal IN ('web','app','api','desconhecido')) NOT VALID + VALIDATE`,
  },
  // c30-e14: a explicação diz o que fazer com o resto
  {
    find: `código novo gravando, backfill com o que se sabe, e só então a constraint.`,
    replace: `código novo gravando, backfill com o que se sabe e um valor que confesse o resto (<code>'desconhecido'</code>), e só então a constraint.`,
  },
];
