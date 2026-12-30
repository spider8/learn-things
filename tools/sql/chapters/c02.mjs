import { drawing, svgFigure } from './marks.mjs';

export const edits = [
  // c02-4: o erro está na entrada sem fuso, e não na saída
  {
    find: svgFigure('timestamptz: entrada convertida para UTC, armazenada como inteiro, exibida no fuso da sessão'),
    replace: drawing('timestamptz-in-out', 'Do texto ao disco, e do disco à tela', 'O fuso do texto, ou o da sessão se o texto não tem, serve para achar o instante e é descartado. Tire o fuso do texto e troque o de quem grava: o valor gravado muda.'),
  },
  // c02-8: as ações, em cadeia
  {
    find: '<td>Raro: reatribuir a um registro “genérico”</td></tr>\n  </tbody>\n</table>\n',
    replace: '<td>Raro: reatribuir a um registro “genérico”</td></tr>\n  </tbody>\n</table>\n\n'
      + drawing('referential-actions', 'Até onde vai o DELETE de uma linha', 'Escolha as ações e apague o autor. <code>CASCADE</code> corre a cadeia inteira, e o comando só conta uma linha; <code>RESTRICT</code> barra na hora, e <code>NO ACTION</code> espera o fim do comando ou, adiada, o <code>COMMIT</code>.') + '\n',
  },
  // c02-8: o 23001 é do PostgreSQL 18
  {
    find: '<p>Repare também no SQLSTATE: violação de <code>RESTRICT</code> é <code>23001</code> (<em>restrict_violation</em>), não <code>23503</code>. Se a sua aplicação traduz <code>23503</code> em “registro em uso”, ela não vai reconhecer o erro de uma FK com <code>RESTRICT</code>.</p>',
    replace: '<p>Repare também no SQLSTATE. Desde o PostgreSQL 18, a violação de <code>RESTRICT</code> é <code>23001</code> (<em>restrict_violation</em>); até o 17, era <code>23503</code>, como a das outras ações. Uma aplicação que traduz <code>23503</code> em “registro em uso” deixa de reconhecer esse erro depois da atualização. Se ela precisa rodar nas duas versões, trate os dois códigos.</p>',
  },
  // c02-11: o que cada ALTER mexe, com o caso do now()
  {
    find: "SELECT * FROM pg_temp.marca('ADD COLUMN ... DEFAULT 0');\n",
    replace: "SELECT * FROM pg_temp.marca('ADD COLUMN ... DEFAULT 0');\nALTER TABLE eventos ADD COLUMN visto timestamptz DEFAULT now();\nSELECT * FROM pg_temp.marca('ADD COLUMN ... DEFAULT now()');\n",
  },
  {
    find: 'precisa de um valor diferente por linha, e isso obriga a reescrever a tabela inteira.</p>\n',
    replace: 'precisa de um valor diferente por linha, e isso obriga a reescrever a tabela inteira.</p>\n\n'
      + '<p>O caso mais comum fica no meio. <code>now()</code> não é constante nem volátil: é <code>STABLE</code>, e devolve o mesmo valor durante o comando inteiro. O PostgreSQL o calcula uma vez no <code>ALTER</code>, guarda o resultado no catálogo e não reescreve nada. O preço é de sentido: num <code>ADD COLUMN visto timestamptz DEFAULT now()</code>, todas as linhas antigas passam a mostrar o instante da migração, que não é quando elas foram vistas.</p>\n\n'
      + drawing('alter-table-cost', 'Três preços de um ALTER TABLE', 'Mexer só no catálogo, ler a tabela inteira ou regravá-la. Um default constante fica no catálogo, e as linhas antigas o recebem na leitura.') + '\n',
  },
  {
    find: 'Quase toda mudança de tipo reescreve a tabela e reconstrói os índices da coluna.',
    replace: 'Quase toda mudança de tipo reescreve a tabela, e uma reescrita reconstrói todos os índices dela, não só os da coluna.',
  },
  // c02-11: NOT ENFORCED, que se confunde com NOT VALID
  {
    find: 'o <code>VALIDATE</code> segura <code>ShareUpdateExclusiveLock</code> durante a varredura.</p>\n',
    replace: `o <code>VALIDATE</code> segura <code>ShareUpdateExclusiveLock</code> durante a varredura.</p>

<p>O PostgreSQL 18 acrescentou um terceiro estado, fácil de confundir com <code>NOT VALID</code>. Uma constraint CHECK ou FK declarada <code>NOT ENFORCED</code> não é verificada nunca, nem nas linhas novas. Ela documenta uma regra que outra parte do sistema garante, e aparece no catálogo com <code>conenforced</code> falso.</p>

<table>
<thead><tr><th></th><th>Linhas novas</th><th>Linhas antigas</th><th>O planner pode usá-la</th></tr></thead>
<tbody>
<tr><td>Normal</td><td>Verificadas</td><td>Verificadas quando a regra foi criada</td><td>Sim</td></tr>
<tr><td><code>NOT VALID</code></td><td>Verificadas</td><td>Por verificar, até o <code>VALIDATE</code></td><td>Não</td></tr>
<tr><td><code>NOT ENFORCED</code></td><td>Não verificadas</td><td>Não verificadas</td><td>Não</td></tr>
</tbody>
</table>

<div class="x-example" id="c02-x68" data-mode="rollback"><div class="x-title">NOT ENFORCED: a regra está escrita, e ninguém confere</div><pre class="x-src">CREATE TABLE medida (
  valor int,
  CONSTRAINT medida_positiva CHECK (valor &gt; 0) NOT ENFORCED
);
INSERT INTO medida VALUES (-1);
SELECT valor FROM medida;
SELECT conname, conenforced, convalidated
FROM pg_constraint WHERE conrelid = 'medida'::regclass;</pre></div>
`,
  },
  // c02-11: do NOT VALID até o VALIDATE
  {
    find: '<code>VALIDATE CONSTRAINT</code> confirma que nenhuma linha viola a regra.</p></template></div>\n',
    replace: `<code>VALIDATE CONSTRAINT</code> confirma que nenhuma linha viola a regra.</p></template></div>

<div class="x-ex" id="c02-e28" data-check="script" data-level="2" data-ordered="1"><div class="x-ex-head"><span class="x-ex-num"></span><span class="x-ex-title">Do NOT VALID ao VALIDATE</span><span class="x-level" data-level="2" title="Dificuldade 2 de 3"></span></div><div class="x-task"><p>O financeiro resolveu o caso do exercício anterior: a dívida do Bruno foi perdoada, e o saldo dele deve ficar em zero. O editor já traz a primeira parte da migração. Complete o script: corrija o saldo e deixe a constraint <code>cadastro_saldo_nao_negativo</code> <strong>validada</strong>, sem apagar nenhuma linha e sem mudar o saldo de mais ninguém.</p></div><pre class="x-starter" hidden>ALTER TABLE cadastro
  ALTER COLUMN saldo TYPE numeric(12,2) USING replace(replace(saldo, '.', ''), ',', '.')::numeric,
  ADD CONSTRAINT cadastro_saldo_nao_negativo CHECK (saldo &gt;= 0) NOT VALID;

</pre><template class="x-hints"><div class="x-hint">Faltam dois comandos. A ordem importa: a validação falha enquanto houver uma linha que quebra a regra.</div><div class="x-hint">Um <code>UPDATE</code> só nas linhas negativas e, depois, <code>ALTER TABLE cadastro VALIDATE CONSTRAINT …</code>.</div></template><pre class="x-solution" hidden>ALTER TABLE cadastro
  ALTER COLUMN saldo TYPE numeric(12,2) USING replace(replace(saldo, '.', ''), ',', '.')::numeric,
  ADD CONSTRAINT cadastro_saldo_nao_negativo CHECK (saldo &gt;= 0) NOT VALID;

UPDATE cadastro SET saldo = 0 WHERE saldo &lt; 0;

ALTER TABLE cadastro VALIDATE CONSTRAINT cadastro_saldo_nao_negativo;</pre><pre class="x-verify" hidden>SELECT c.id, c.nome, c.saldo,
       (SELECT convalidated FROM pg_constraint
        WHERE conname = 'cadastro_saldo_nao_negativo' AND conrelid = 'cadastro'::regclass) AS validada
FROM cadastro c ORDER BY c.id;</pre><template class="x-explain"><p>Trocar os dois últimos comandos de lugar dá <code>23514</code>: o <code>VALIDATE</code> lê a tabela, encontra os -20,50 e para. O <code>UPDATE</code> passa porque a linha <em>nova</em> do Bruno, com zero, cumpre a regra. Num sistema em produção, os três passos seriam três transações: o lock forte do <code>ADD</code> dura um instante, a correção pode ser feita com calma, e o <code>VALIDATE</code> lê a tabela sem parar ninguém. Apagar a constraint e criá-la de novo sem <code>NOT VALID</code> chegaria ao mesmo estado, mas leria a tabela inteira com o lock mais forte.</p></template></div>
`,
  },
  // resumo
  {
    find: '<code>RESTRICT</code> é imediata e erra com <code>23001</code>. CASCADE é recursivo.',
    replace: '<code>RESTRICT</code> é imediata e erra com <code>23001</code> (<code>23503</code> até o PostgreSQL 17). CASCADE é recursivo.',
  },
  {
    find: '<code>ADD COLUMN</code> com default constante é instantâneo; com default volátil, reescreve.',
    replace: '<code>ADD COLUMN</code> com default constante ou <code>now()</code> é instantâneo; com default volátil, reescreve.',
  },
  {
    find: `A defesa é <code>SET lock_timeout = '2s'</code> na sessão da migração (e tentar de novo em caso de falha).</p>`,
    replace: `A defesa é <code>SET lock_timeout = '2s'</code> na sessão da migração (e tentar de novo em caso de falha). A <a href="#c20-8">figura do capítulo 20</a> mostra essa fila passo a passo, com quatro comandos e com o limite ligado ou não.</p>`,
  },
  {
    find: `com <em>TOAST</em> para valores grandes`,
    replace: `com os valores grandes guardados fora da linha, no <a href="#c22-5">TOAST</a>`,
  },
  {
    find: `o que piora cache e WAL)`,
    replace: `o que piora o cache e aumenta o WAL, o log de escrita do <a href="#c18-4">capítulo 18</a>)`,
  },
  {
    find: `a tupla gravada com <code>pageinspect</code>. A`,
    replace: `a tupla gravada com <code>pageinspect</code>, a extensão que lê os bytes de uma página. A`,
  },
  {
    find: `Ele usa um índice GiST;`,
    replace: `Ele usa um índice <a href="#c14-8">GiST</a>;`,
  },
  {
    find: `nem para os <em>shared buffers</em> (usam <code>temp_buffers</code>, memória da sessão)`,
    replace: `nem para os <em>shared buffers</em>, o cache de páginas do servidor (usam <code>temp_buffers</code>, memória da sessão)`,
  },
  {
    find: `no modo transação (PgBouncer)`,
    replace: `no modo transação (<a href="#c30-4">PgBouncer</a>)`,
  },
  // c02-x18: o cartão mostra três resultados, e a hora sem fuso é uma coluna do terceiro
  {
    find: `<p>Os três primeiros resultados são o mesmo valor armazenado. O último mostra o comportamento de <code>timestamp</code>: o <code>-03</code> do literal foi simplesmente ignorado.`,
    replace: `<p>A coluna <code>instante</code> dos três resultados é o mesmo valor armazenado. A coluna <code>sem_fuso_ignora_o_offset</code>, no terceiro, mostra o comportamento de <code>timestamp</code>: o <code>-03</code> do literal foi simplesmente ignorado.`,
  },
];
