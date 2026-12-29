// Capítulo 28, migrations: NOT ENFORCED não é NOT VALID, e as regras do squawk pelo nome que têm hoje.
import { drawing, svgFigure } from './marks.mjs';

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
  'A tabela é lida inteira nos dois jeitos. O que muda é quem fica do lado de fora enquanto isso acontece.')}
<p>O setup criou <code>faturas_conta_fk</code> (FK para`,
  },
  {
    find: `é o mesmo efeito de um <code>VACUUM FULL</code>.</p>`,
    replace: `é o mesmo efeito de um <code>VACUUM FULL</code>. No PostgreSQL 19, esse efeito sozinho sai sem parar a tabela, com <code>REPACK (CONCURRENTLY)</code>. Ele exige chave primária ou outra <em>replica identity</em> por índice, e o mesmo espaço livre. Mudar o tipo de uma coluna continua sendo um <code>ALTER TABLE</code>, com o lock inteiro.</p>`,
  },
];
