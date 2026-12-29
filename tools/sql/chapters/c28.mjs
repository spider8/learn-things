// Capítulo 28, migrations: NOT ENFORCED não é NOT VALID, e as regras do squawk pelo nome que têm hoje.
import { drawing, svgFigure } from './marks.mjs';

// A lista das três fases, já com a correção do `native.mjs`: a figura `cic-phases` a substitui.
const phases = `que convive com escritas, ao custo de mais trabalho:</p>
<ol>
  <li>Registra o índice no catálogo como inválido e não pronto (<code>indisvalid = false</code>, <code>indisready = false</code>) e faz commit. A partir daí, transações novas sabem que o índice existe (e evitam HOT updates que o quebrariam), mas ainda não inserem nele.</li>
  <li>Espera terminar toda transação que poderia escrever na tabela sem enxergar o índice novo. Depois varre a tabela, constrói o índice com um snapshot e marca <code>indisready = true</code>: daí em diante, toda escrita mantém o índice.</li>
  <li>Espera de novo, faz uma segunda varredura para incluir as linhas escritas durante a primeira, espera as transações com snapshot anterior a ela (que poderiam não achar no índice uma linha que ainda enxergam) e marca <code>indisvalid = true</code>.</li>
</ol>`;

export const edits = [
  {
    find: `A promoção é só catálogo, mas pede <code>ACCESS EXCLUSIVE</code>: use <code>lock_timeout</code>.</p>`,
    replace: `A promoção é só catálogo, mas pede <code>ACCESS EXCLUSIVE</code>: use <code>lock_timeout</code>.</p>
<p>Não confunda com <code>NOT ENFORCED</code>, que o PostgreSQL 18 aceita em <code>CHECK</code> e <code>FOREIGN KEY</code>. <code>NOT VALID</code> cobra a regra de toda linha nova e deixa as antigas para o <code>VALIDATE</code>. <code>NOT ENFORCED</code> não cobra de ninguém: a constraint fica no catálogo como documentação, e o <code>VALIDATE</code> dá erro. Numa migration, é quase sempre o primeiro que você quer.</p>`,
  },
  {
    find: `<figure class="x-static"><figcaption>shell</figcaption><pre><code data-lang="shell">$ squawk migrations/20251103_faturas.sql
migrations/20251103_faturas.sql:3:1: warning: require-concurrent-index-creation
   3 | CREATE INDEX faturas_status_idx ON faturas (status);
  note: Creating an index blocks writes.
  help: Create the index CONCURRENTLY.
migrations/20251103_faturas.sql:5:1: warning: adding-foreign-key-constraint
   5 | ALTER TABLE faturas ADD CONSTRAINT faturas_conta_fk FOREIGN KEY (conta_id) REFERENCES contas (id);
  help: Add NOT VALID to the constraint in one transaction and then VALIDATE it in a separate transaction.</code></pre></figure>`,
    replace: `<p>Cada aviso traz o arquivo, a linha, o nome da regra e a receita. Numa migration como a das faturas, as linhas abaixo acionam estas regras, com os nomes da documentação do squawk em dezembro de 2026:</p>
<figure class="x-static"><figcaption>PostgreSQL</figcaption><pre><code data-lang="postgresql">-- require-lock-timeout: falta um SET lock_timeout antes de tudo
CREATE INDEX faturas_status_idx ON faturas (status);       -- require-concurrent-index-creation
ALTER TABLE faturas ADD CONSTRAINT faturas_conta_fk
  FOREIGN KEY (conta_id) REFERENCES contas (id);           -- adding-foreign-key-constraint
ALTER TABLE contas ADD CONSTRAINT contas_email_key
  UNIQUE (email);                                          -- disallowed-unique-constraint
ALTER TABLE perfis ALTER COLUMN pontos SET NOT NULL;       -- adding-not-nullable-field
ALTER TABLE contas DROP COLUMN nome_completo;              -- ban-drop-column</code></pre></figure>`,
  },
  {
    find: svgFigure('Os seis passos do expand/contract'),
    replace: drawing('expand-contract-walk', 'Uma coluna muda de nome com a aplicação no ar',
      'Em todo momento há servidores velhos e novos no ar. Cada passo só é seguro se os dois funcionam.'),
  },
  {
    find: `<p>O setup criou <code>faturas_conta_fk</code> (FK para`,
    replace: `${drawing('migration-timeline', 'Quem espera enquanto a tabela é lida',
  'Cada tarefa pede uma trava, e o jeito de pedi-la muda quem fica do lado de fora, e por quanto tempo.')}
<p>O setup criou <code>faturas_conta_fk</code> (FK para`,
  },
  {
    find: `é o mesmo efeito de um <code>VACUUM FULL</code>.</p>`,
    replace: `é o mesmo efeito de um <code>VACUUM FULL</code>. No PostgreSQL 19, esse efeito sozinho sai sem parar a tabela, com <code>REPACK (CONCURRENTLY)</code>. Ele exige chave primária ou outra <em>replica identity</em> por índice, e o mesmo espaço livre. Mudar o tipo de uma coluna continua sendo um <code>ALTER TABLE</code>, com o lock inteiro.</p>`,
  },
  {
    find: `<code>pg_relation_filenode()</code> lê esse número.</p>`,
    replace: `<code>pg_relation_filenode()</code> lê esse número. O que cada comando faz com o catálogo, com as linhas e com os índices está na <a href="#c02-11">figura do capítulo 2</a>.</p>`,
  },
  {
    find: svgFigure('Fila de locks: um ALTER TABLE esperando atrás de uma transação longa bloqueia os SELECTs que chegam depois'),
    replace: `<p>O segundo mecanismo é o que mais surpreende, e a <a href="#c20-8">figura do capítulo 20</a> o mostra passo a passo. Deixe-a no <code>ADD COLUMN</code> com um relatório aberto, veja quem para, e depois ligue o <code>lock_timeout</code>. O problema raramente é o lock em si: é o tempo que o pedido passa na fila, barrando quem chega depois.</p>`,
  },
  {
    find: phases,
    replace: `que convive com escritas. O preço é que o índice não pode nascer pronto: enquanto a tabela é lida, ela continua mudando.</p>
<p>O CIC resolve isso com duas marcas em <code>pg_index</code>, e dá um <code>COMMIT</code> a cada virada. Com <code>indisready</code> ligada, toda escrita passa a manter o índice. Com <code>indisvalid</code>, as consultas passam a usá-lo. Entre uma e outra ele lê a tabela duas vezes: a primeira leitura constrói, e a segunda acha o que entrou durante a primeira. Antes de cada virada, espera quem ainda não sabe dela.</p>
${drawing('cic-phases', 'Um índice que se constrói com a tabela em uso',
  'Primeiro todos passam a escrever no índice, depois ele recebe o passado, e só no fim alguém o lê. Cancele o comando nas duas esperas e compare o que sobra.')}
<p>Já no primeiro passo, com as duas marcas desligadas, as transações novas sabem que o índice existe. É o que as faz evitar um HOT update que deixaria a linha fora dele.</p>`,
  },
  {
    find: `com uma pausa entre eles se o sistema estiver sob carga.</p>`,
    replace: `com uma pausa entre eles. A pausa não é só gentileza: sem um <code>VACUUM</code> entre um lote e outro, a tabela dobra do mesmo jeito.</p>
${drawing('backfill-batches', 'O lote e a pausa', 'Dividir em lotes não basta. É a pausa entre eles que deixa o <code>VACUUM</code> devolver o espaço do lote anterior. Os tamanhos são de uma tabela de 1 milhão de linhas, medida.')}`,
  },
  // ---- e13 e e19 passam a ser corrigidos: tools/sql/checks/c28.json ----
  {
    find: `id="c28-e13" data-check="none"`,
    replace: `id="c28-e13" data-check="script"`,
  },
  {
    find: `<pre class="x-starter" hidden></pre><template class="x-hints"></template><pre class="x-solution" hidden>SET lock_timeout = '5s';`,
    replace: `<pre class="x-starter" hidden></pre><template class="x-hints"><div class="x-hint">Um <code>CREATE INDEX CONCURRENTLY</code> que falha deixa o índice no catálogo, inválido e com o nome ocupado. O que a segunda execução encontra?</div><div class="x-hint"><code>IF NOT EXISTS</code> só olha o nome. Se o índice inválido já está lá, ele pula a criação.</div><div class="x-hint">Tire o resto antes de criar, também sem travar: <code>DROP INDEX CONCURRENTLY IF EXISTS …</code>. O <code>lock_timeout</code> vem antes dos dois.</div></template><pre class="x-solution" hidden>SET lock_timeout = '5s';`,
  },
  {
    find: `<p>O <code>DROP … IF EXISTS</code> incondicional é simples e correto`,
    replace: `<p>A correção roda o seu script num banco limpo e em outro que tem o índice inválido. Ela não consegue ver se você limitou a espera, então confira o <code>lock_timeout</code> você mesmo.</p>
<p>O <code>DROP … IF EXISTS</code> incondicional é simples e correto`,
  },
  {
    find: `id="c28-e19" data-check="none"`,
    replace: `id="c28-e19" data-check="script"`,
  },
  {
    find: `indicando o que vai em transação e o que não vai:</p>`,
    replace: `indicando, em comentários, o que vai em transação e o que não vai. Mantenha o nome <code>pago_ck</code> e faça o backfill em dois lotes ou mais, por faixas de <code>id</code> (elas vão de 1 a 80.000):</p>`,
  },
  {
    find: `<pre class="x-starter" hidden></pre><template class="x-hints"></template><pre class="x-solution" hidden>-- migration 1 (transação curta)
SET lock_timeout = '3s';
ALTER TABLE faturas ADD COLUMN pago_em timestamptz;

-- passo 2: deploy do código que preenche pago_em em todo pagamento novo

-- passo 3 (script, fora de transação longa): backfill em lotes
--   UPDATE faturas SET pago_em = vence_em
--   WHERE id &gt; $ultimo AND id &lt;= $ultimo + 5000 AND status = 'paga' AND pago_em IS NULL;
--   COMMIT a cada lote

-- migration 4 (transação curta)
SET lock_timeout = '3s';
ALTER TABLE faturas ADD CONSTRAINT pago_ck CHECK (status &lt;&gt; 'paga' OR pago_em IS NOT NULL) NOT VALID;

-- migration 5 (outra transação, lock fraco)
ALTER TABLE faturas VALIDATE CONSTRAINT pago_ck;

-- migration 6 (sem transação)
CREATE INDEX CONCURRENTLY IF NOT EXISTS faturas_pago_em_idx ON faturas (pago_em);`,
    replace: `<pre class="x-starter" hidden></pre><template class="x-hints"><div class="x-hint">Que locks a transação original segura ao mesmo tempo, e até quando? Cada comando pesado tem de terminar antes de o próximo começar.</div><div class="x-hint">A regra <code>NOT VALID</code> já vale para toda linha alterada. Ponha-a depois que o backfill terminar, e valide num comando à parte.</div><div class="x-hint">Dois <code>UPDATE</code>s com <code>id &lt;= 40000</code> e <code>id &gt; 40000</code> já são dois lotes. Um bloco <code>DO</code> com um laço e <code>COMMIT</code> dentro faz lotes de qualquer tamanho.</div></template><pre class="x-solution" hidden>-- migration 1 (transação curta)
SET lock_timeout = '3s';
ALTER TABLE faturas ADD COLUMN pago_em timestamptz;

-- passo 2: deploy do código que preenche pago_em em todo pagamento novo

-- passo 3 (script, fora de transação): backfill em lotes, com um COMMIT em cada um.
-- Em produção, com uma pausa entre eles
DO $$
DECLARE
  ultimo int := 0;
BEGIN
  WHILE ultimo &lt; (SELECT max(id) FROM faturas) LOOP
    UPDATE faturas SET pago_em = vence_em
    WHERE id &gt; ultimo AND id &lt;= ultimo + 5000 AND status = 'paga' AND pago_em IS NULL;
    COMMIT;
    ultimo := ultimo + 5000;
  END LOOP;
END $$;

-- migration 4 (transação curta)
ALTER TABLE faturas ADD CONSTRAINT pago_ck CHECK (status &lt;&gt; 'paga' OR pago_em IS NOT NULL) NOT VALID;

-- migration 5 (outra transação, lock fraco)
ALTER TABLE faturas VALIDATE CONSTRAINT pago_ck;

-- migration 6 (sem transação)
CREATE INDEX CONCURRENTLY IF NOT EXISTS faturas_pago_em_idx ON faturas (pago_em);
RESET lock_timeout;`,
  },
  {
    find: `uma transação longa segura o <em>xmin horizon</em> e impede`,
    replace: `uma transação longa segura o <a href="#c19-9">horizonte xmin</a> e impede`,
  },
  {
    find: `A view guarda a lista de colunas do momento em que foi criada: <code>SELECT *</code> é expandido no <code>CREATE VIEW</code>. Se você adicionar uma coluna em <code>cobrancas</code> depois, a view <code>faturas</code> não a mostra até ser recriada com <code>CREATE OR REPLACE VIEW</code>. Para uma view de transição de poucos dias isso raramente importa, mas é uma surpresa clássica.`,
    replace: `Como você viu no <a href="#c26-1">capítulo 27</a>, a view guarda a lista de colunas do dia em que nasceu. Uma coluna criada depois em <code>cobrancas</code> só aparece em <code>faturas</code> com um <code>CREATE OR REPLACE VIEW</code>. Para uma view de transição, de poucos dias, isso raramente importa.`,
  },
  {
    find: `o PostgreSQL falha com <code>0A000</code> em vez`,
    replace: `o PostgreSQL falha com <code>0A000</code> (<a href="#c21-10">capítulo 21</a>) em vez`,
  },
  // c28-q2: 0 desliga o limite, não falha na hora
  {
    find: `<code>NOWAIT</code> é o caso extremo de <code>lock_timeout = 0+</code> (falha na hora), útil mas não resolve a causa.`,
    replace: `<code>NOWAIT</code> é o caso extremo, o de quem não espera nada e falha na hora: útil, mas não resolve a causa. E <code>lock_timeout = 0</code> não é isso: ele desliga o limite, e a espera volta a não ter fim.`,
  },
];
