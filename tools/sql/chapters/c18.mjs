// Capítulo 18, transações e isolamento: de quando é a foto que cada comando lê, e quem escreve por baixo dela.
import { drawing, exercise, svgFigure } from './marks.mjs';

const problems = [
  'ler um valor que a outra transação ainda não confirmou',
  'dois médicos saem juntos do plantão, cada um depois de contar 2',
  'somar saldos, um por vez, enquanto uma transferência confirma',
  'gravar por cima do depósito de outro um valor calculado antes dele',
  'contar os pedidos duas vezes e achar um a mais',
  'duas reservas da mesma sala, cada uma depois de contar zero',
];
const levels = (values) => `SELECT caso, upper(nivel) AS nivel
FROM (VALUES
${problems.map((text, i) => `  (${i + 1}, '${values[i]}')${i < 5 ? ',' : ''}`.padEnd(values[i].length < 2 ? 12 : 27) + `-- ${text}`).join('\n')}
) AS p (caso, nivel)
ORDER BY caso;`;

export const edits = [
  // c18-2: a pilha de savepoints e o xid de cada linha
  {
    find: `<div class="x-example" id="c18-x7"`,
    replace: `<p>O subxid só nasce na primeira escrita depois do savepoint. Voltar ao savepoint aborta esse subxid e deixa a marca na pilha: a próxima escrita ganha outro. A figura abre com os cinco primeiros comandos do exercício 3, com outros nomes: preveja quem sobra e termine a sequência nela.</p>
${drawing('savepoint-stack', 'Quem escreveu cada linha', 'Voltar a um savepoint não apaga nada: marca o xid como abortado, e as linhas dele deixam de ser vistas.')}
<div class="x-example" id="c18-x7"`,
  },
  // c18-3: quando a unicidade é conferida
  {
    find: `<div class="x-example" id="c18-x11"`,
    replace: `${drawing('when-unique-checks', 'O mesmo UPDATE, três momentos de checagem', 'O índice de <code>posicao</code>, linha a linha. O que muda é quando alguém pergunta se há duas na mesma posição.')}
<div class="x-example" id="c18-x11"`,
  },
  // c18-4: o que o cliente espera
  {
    find: `<p><code>synchronous_commit</code> decide o que o servidor espera antes de responder ao <code>COMMIT</code>:</p>`,
    replace: `<p><code>synchronous_commit</code> decide o que o servidor espera antes de responder ao <code>COMMIT</code>. O caminho do registro de commit é sempre o mesmo: memória, disco, réplica. O que muda é em que ponto dele o cliente ouve “ok”:</p>
${drawing('commit-durability', 'Quando o cliente ouve “ok”', 'Tudo o que o cliente ouviu antes do disco pode sumir numa queda, mas sempre inteiro. A réplica da figura é síncrona.')}
<p>Os cinco valores, do que espera menos ao que espera mais:</p>`,
  },
  // c18-5: as anomalias, uma a uma, antes da tabela dos níveis
  {
    find: `e o resultado é mais forte que o mínimo do padrão em quase todos os níveis.</p>`,
    replace: `e o resultado é mais forte que o mínimo do padrão em quase todos os níveis.</p>
<p>Os nomes das anomalias ficam em inglês em toda documentação. Cada um descreve uma sequência de comandos:</p>
<ul>
  <li><strong>Dirty read</strong>: ler o que outra transação escreveu e ainda não confirmou.</li>
  <li><strong>Non-repeatable read</strong>: ler a mesma linha duas vezes na mesma transação e receber valores diferentes.</li>
  <li><strong>Phantom</strong>: repetir uma consulta e achar linhas que não estavam lá.</li>
  <li><strong>Read skew</strong>: ler duas linhas em momentos diferentes e montar um estado que nunca existiu.</li>
  <li><strong>Lost update</strong>: gravar por cima do que outra transação gravou um valor calculado antes dela.</li>
  <li><strong>Write skew</strong>: duas transações leem a mesma coisa, cada uma escreve numa linha diferente, e as duas escritas juntas quebram uma regra que cada uma respeitou.</li>
</ul>
<p>Na figura, as mesmas duas sessões rodam os mesmos comandos em cada nível. A faixa colorida é o <em>snapshot</em>, a foto do banco que o comando lê. Em <code>READ COMMITTED</code> ela dura um comando; nos outros dois, vai do primeiro comando ao fim da transação.</p>
${drawing('anomaly-by-level', 'De quando é a foto', 'Leve cada caso até o último passo para preencher a tabela. O nível não muda os comandos: muda a foto que eles leem.')}
<p>A tabela completa, com o que o padrão pede e o que o PostgreSQL faz:</p>`,
  },
  // c18-6: a figura do lost update era um SVG com uma parte do que a da seção 5 mostra
  {
    find: svgFigure('Linha do tempo de um lost update entre duas sessões'),
    replace: `<p>Volte à figura da seção 5 e escolha <em>lost update</em>. As duas sessões leem 100, A grava 150, B grava 80, e os 50 depositados somem. O problema não é a escrita concorrente: essa o PostgreSQL bloqueia, e B espera A terminar. O problema é que o 80 foi calculado fora do banco, a partir de uma leitura velha.</p>`,
  },
  {
    find: `<p>O laboratório grava o cenário da figura e, em seguida, a primeira correção: deixar o banco fazer a conta.`,
    replace: `<p>O laboratório grava esse cenário e, em seguida, a primeira correção: deixar o banco fazer a conta.`,
  },
  {
    find: `<div class="x-ex" id="c18-e12" data-check="none"`,
    replace: `<div class="x-ex" id="c18-e12" data-check="result"`,
  },
  {
    find: `O que acontece com B em cada variação isolada? E qual o saldo final em cada uma?</p></div><pre class="x-starter" hidden></pre>`,
    replace: `O que acontece com B em cada variação isolada, e qual o saldo no fim, antes de qualquer retry?</p><p>Responda trocando os valores do <code>VALUES</code>: na coluna <code>b</code>, <code>40001</code> se B recebe o erro ou <code>ok</code> se B confirma.</p></div><pre class="x-starter" hidden>SELECT *
FROM (VALUES
  (1, '?', 0),   -- B atômico, A faz COMMIT
  (2, '?', 0)    -- B grava 80, A faz ROLLBACK
) AS v (variacao, b, saldo_final);</pre>`,
  },
  {
    find: `<pre class="x-solution" hidden>-- Variação 1 (B atômico, A faz COMMIT): B recebe 40001 mesmo assim. Saldo final 150 (até o retry de B).
-- Variação 2 (B grava 80, A faz ROLLBACK): B prossegue, grava 80 e commita. Saldo final 80, que está correto.</pre>`,
    replace: `<pre class="x-solution" hidden>SELECT *
FROM (VALUES
  (1, '40001', 150),   -- B atômico, A faz COMMIT: B recebe o erro mesmo assim
  (2, 'ok', 80)        -- B grava 80, A faz ROLLBACK: B prossegue, e 80 está correto
) AS v (variacao, b, saldo_final);</pre>`,
  },
  // c18-7: as setas do SSI
  {
    find: `qualquer escrita na tabela vira conflito.</p>`,
    replace: `qualquer escrita na tabela vira conflito.</p>
<p>No plantão são só duas transações: A leu o que B escreveu, e B leu o que A escreveu. T1 e T3 são a mesma, e o ciclo se fecha com duas setas.</p>
${drawing('rw-dependencies', 'As marcas de leitura e as setas', 'Uma seta por si não é problema. Uma transação com seta entrando e seta saindo pode fechar um ciclo, e o PostgreSQL derruba uma antes de descobrir.')}`,
  },
  {
    find: `SET TRANSACTION ISOLATION LEVEL SERIALIZABLE;
SELECT de_plantao FROM plantao WHERE medico = 'Alice';`,
    replace: `SET TRANSACTION ISOLATION LEVEL SERIALIZABLE;
SET LOCAL enable_seqscan = off;
SELECT de_plantao FROM plantao WHERE medico = 'Alice';`,
  },
  {
    find: `Em tabelas grandes, índices nas colunas do <code>WHERE</code> reduzem muito os falsos positivos do SSI.</p>`,
    replace: `Em tabelas grandes, índices nas colunas do <code>WHERE</code> reduzem muito os falsos positivos do SSI.</p>
<p>O <code>enable_seqscan = off</code> só está aí porque <code>plantao</code> tem três linhas. Depois de um <code>ANALYZE</code>, o planner sabe disso e prefere ler a tabela inteira até para buscar um médico, e a primeira consulta já marcaria a relação.</p>`,
  },
  {
    find: `colunas <code>locktype</code> e <code>relation</code> (convertida para texto com <code>::regclass::text</code>).</p>`,
    replace: `colunas <code>locktype</code> e <code>relation</code> (convertida para texto com <code>::regclass::text</code>). A tabela é tão pequena que o planner pode preferir lê-la inteira: comece com <code>SET LOCAL enable_seqscan = off</code>.</p>`,
  },
  {
    find: `<pre class="x-solution" hidden>SET TRANSACTION ISOLATION LEVEL SERIALIZABLE;
SELECT * FROM plantao WHERE medico = 'Caio';`,
    replace: `<pre class="x-solution" hidden>SET LOCAL enable_seqscan = off;
SET TRANSACTION ISOLATION LEVEL SERIALIZABLE;
SELECT * FROM plantao WHERE medico = 'Caio';`,
  },
  // c18-8: a busca na foto e a conferência na versão nova
  {
    find: `<div class="x-lab" id="c18-lab8"`,
    replace: `${drawing('epq-recheck', 'Procura na foto, confere no presente', 'A linha 1 passou a valer 10, mas já tinha sido descartada. Troque o comando de B e veja quando a conferência protege e quando surpreende.')}
<div class="x-lab" id="c18-lab8"`,
  },
  // c18-e15: a solução roda sozinha, e diz que com count(*) o FOR UPDATE nem é aceito
  {
    find: `-- 1) Constraint de exclusão (a melhor):
ALTER TABLE reservas ADD COLUMN`,
    replace: `CREATE TABLE reservas (sala_id int NOT NULL, inicio timestamptz NOT NULL, fim timestamptz NOT NULL, CHECK (fim > inicio));
-- 1) Constraint de exclusão (a melhor):
ALTER TABLE reservas ADD COLUMN`,
  },
  {
    find: `<p>O conflito é sobre uma linha que ainda não existe: quando as duas transações fazem o <code>SELECT</code>, não há reserva sobreposta para travar, então <code>FOR UPDATE</code> trava zero linhas e as duas inserem.`,
    replace: `<p>Com <code>count(*)</code>, o PostgreSQL recusa o <code>FOR UPDATE</code>: o resultado de uma agregação não aponta para as linhas da tabela, e não há o que travar. Trocar a consulta por <code>SELECT sala_id … FOR UPDATE</code> e contar na aplicação também não resolve. O conflito é sobre uma linha que ainda não existe: quando as duas transações fazem o <code>SELECT</code>, não há reserva sobreposta, então o <code>FOR UPDATE</code> trava zero linhas e as duas inserem.`,
  },
  {
    find: `<div class="x-ex" id="c18-e16" data-check="none"`,
    replace: `<div class="x-ex" id="c18-e16" data-check="result"`,
  },
  {
    find: `Mantendo o resto, quantas linhas B apaga, e quais linhas sobram na tabela?</p></div><pre class="x-starter" hidden></pre>`,
    replace: `Mantendo o resto, quantas linhas B apaga, e o que sobra na tabela?</p><p>Responda trocando os zeros por números: quantas B apagou, e o <code>id</code> e o <code>hits</code> da linha que sobra.</p></div><pre class="x-starter" hidden>SELECT 0 AS apagadas, 0 AS id, 0 AS hits;</pre>`,
  },
  {
    find: `<pre class="x-solution" hidden>-- B apaga 1 linha (id 2). Sobra (1, 10).</pre>`,
    replace: `<pre class="x-solution" hidden>SELECT 1 AS apagadas, 1 AS id, 10 AS hits;</pre>`,
  },
  // c18-10: o nível mais fraco que basta
  {
    find: `Verifique com <code>pg_xact_status</code> ou torne a operação idempotente.</p></template></div>`,
    replace: `Verifique com <code>pg_xact_status</code> ou torne a operação idempotente.</p></template></div>
${exercise({
      id: 'c18-e21',
      number: 21,
      title: 'O nível mais fraco que basta',
      level: 2,
      check: 'result',
      task: '<p>Seis problemas de concorrência. Para cada um, troque o <code>?</code> pelo nível <strong>mais fraco</strong> do PostgreSQL que o impede sozinho, sem trava e sem mudar os comandos: <code>READ COMMITTED</code>, <code>REPEATABLE READ</code> ou <code>SERIALIZABLE</code>. Impedir com um erro <code>40001</code> também conta.</p>',
      starter: levels(['?', '?', '?', '?', '?', '?']),
      hints: [
        'Pergunte de quando é a foto. Se o problema some quando todas as leituras vêm do mesmo instante, <code>REPEATABLE READ</code> basta.',
        'Se as duas transações leram a mesma foto certa e escreveram em lugares diferentes, a foto não ajuda: só quem acompanha as dependências percebe.',
      ],
      solution: levels(['READ COMMITTED', 'SERIALIZABLE', 'REPEATABLE READ', 'REPEATABLE READ', 'REPEATABLE READ', 'SERIALIZABLE']),
      explain: '<p>O caso 1 é o <em>dirty read</em>, que nenhum nível do PostgreSQL deixa acontecer. Os casos 3 e 5 (<em>read skew</em> e <em>phantom</em>) somem com uma foto só para a transação inteira. No 4, o <em>lost update</em>, a foto única também resolve, mas com um erro: a linha mudou depois dela, e o <code>UPDATE</code> cai com <code>40001</code>.</p><p>Os casos 2 e 6 são <em>write skew</em>. Cada transação leu uma foto correta e escreveu onde a outra não escreveu, então não há o que o <code>REPEATABLE READ</code> possa recusar. No 6 as escritas são <code>INSERT</code>s, e o que denuncia o conflito é a marca deixada pela leitura que contou zero.</p>',
    })}`,
  },
  {
    find: `(o capítulo de MVCC fala de`,
    replace: `(o <a href="#c19-8">capítulo 19</a> fala de`,
  },
  {
    find: `Voltaremos a isso no capítulo de locks.`,
    replace: `Voltaremos a isso no <a href="#c20-4">capítulo 20</a>.`,
  },
  {
    find: `como o capítulo de locks detalha`,
    replace: `como o <a href="#c20-4">capítulo 20</a> detalha`,
  },
  {
    find: `ele produz deadlocks (capítulo de locks)`,
    replace: `ele produz deadlocks (<a href="#c20-7">capítulo 20</a>)`,
  },
  {
    find: `O capítulo de locks abre esse`,
    replace: `O <a href="#c20-4">capítulo 20</a> abre esse`,
  },
  {
    find: `O capítulo de locks grava isso`,
    replace: `O <a href="#c20-5">capítulo 20</a> grava isso`,
  },
];
