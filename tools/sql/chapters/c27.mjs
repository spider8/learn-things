// Capítulo 27, segurança: o que o driver do curso faz com sslmode, o RETURNING que passa pela policy de leitura e
// o TRUNCATE que não passa por nenhuma.
import { drawing, exercise } from './marks.mjs';

export const edits = [
  {
    find: '<p>Ser membro de uma role dá duas capacidades distintas, que desde o PostgreSQL 16 se controlam separadamente em cada <code>GRANT</code>:</p>',
    replace: '<p>Entrar numa role traz três opções, e desde o PostgreSQL 16 cada <code>GRANT</code> liga e desliga cada uma em separado:</p>',
  },
  {
    find: '<li><strong><code>ADMIN</code></strong>: o membro pode conceder e revogar a membership para outros.</li>',
    replace: '<li><strong><code>ADMIN</code></strong>: o membro pode conceder a role a outros e revogá-la. Vem desligada: só vale com <code>WITH ADMIN TRUE</code>.</li>',
  },
  {
    find: `<li>sem nenhuma permissiva aplicável, nada passa, mesmo que haja restritivas.</li>
</ul>`,
    replace: `<li>sem nenhuma permissiva aplicável, nada passa, mesmo que haja restritivas.</li>
</ul>
<p>Um comando pode passar por mais de uma. <code>INSERT … RETURNING</code> devolve linhas, então passa também pela policy de leitura. Com uma policy que deixa inserir qualquer linha e outra que só deixa ler as suas, um <code>INSERT</code> em nome de outra pessoa entra, e o mesmo <code>INSERT</code> com <code>RETURNING id</code> falha com <code>42501</code>. ORMs acrescentam o <code>RETURNING</code> sozinhos, e por isso o erro aparece na aplicação e não no <code>psql</code>.</p>`,
  },
  {
    find: `<li><strong>Funções <code>SECURITY DEFINER</code></strong> rodam como o dono, igualmente fora da RLS.</li>`,
    replace: `<li><strong>Funções <code>SECURITY DEFINER</code></strong> rodam como o dono, igualmente fora da RLS.</li>
  <li><strong><code>TRUNCATE</code> apaga de todo mundo.</strong> Ele não olha linha a linha, então não olha policy: uma role com esse privilégio esvazia a tabela dos 40 tenants de uma vez. Não conceda <code>TRUNCATE</code> à aplicação.</li>`,
  },
  {
    find: `Funções de hash de uso geral, como SHA-256, falham nos dois critérios. O PostgreSQL`,
    replace: `Uma função de hash de uso geral, como a SHA-256, falha no primeiro critério, porque foi feita para ser rápida. Usada sem salt, falha no segundo também. O PostgreSQL`,
  },
  {
    find: `reject        # sem TLS, nada`,
    replace: `reject        # o que não casou acima, com ou sem TLS`,
  },
  {
    find: `No node-postgres: <code>ssl: { rejectUnauthorized: true, ca: … }</code>. O padrão`,
    replace: `No node-postgres: <code>ssl: { rejectUnauthorized: true, ca: … }</code>. Essas regras são da <code>libpq</code>, a biblioteca do <code>psql</code>. No node-postgres, <code>sslmode=require</code> na string de conexão já verifica o certificado e o nome, a não ser que a string traga também <code>uselibpqcompat=true</code>. O padrão`,
  },
  {
    find: `A string de conexão da aplicação usa <code>sslmode=require</code>. Contra o que ela protege?`,
    replace: `Um script de backup chama o <code>pg_dump</code> com <code>sslmode=require</code> na string de conexão. Contra o que isso protege?`,
  },
  {
    find: `(com SCRAM, a senha em si não trafega, mas a sessão inteira, sim).</p>`,
    replace: `(com SCRAM, a senha em si não trafega, mas a sessão inteira, sim). O <code>pg_dump</code> e o <code>psql</code> usam a <code>libpq</code>; outros drivers podem dar outro sentido à mesma palavra, e o node-postgres é um deles.</p>`,
  },
  {
    find: `<h3>RLS no plano</h3>`,
    replace: `${drawing('rls-rows', 'Quais linhas esta role vê',
      'Permissivas somam, restritivas cortam, e quem é dono passa por fora. A linha escondida não dá erro: ela não existe.')}
<h3>RLS no plano</h3>`,
  },
  {
    find: `e o <code>information_schema</code> expande isso.</p>`,
    replace: `e o <code>information_schema</code> expande isso.</p>
${drawing('privilege-path', 'Porta por porta até a coluna',
  'O pedido passa porta por porta. Herdar abre portas; assumir troca de pessoa.')}`,
  },
  {
    find: `porque a resolução de nomes dentro da função é feita como o dono.</p>`,
    replace: `porque a resolução de nomes dentro da função é feita como o dono.</p>
${drawing('search-path-hijack', 'Quem chega primeiro no caminho',
  'A função roda como o dono, mas procura os nomes no caminho de quem chamou. Quem escolhe o caminho escolhe o código.')}`,
  },
  {
    find: `<div class="x-ex" id="c27-e11"`,
    replace: `${exercise({
      id: 'c27-e15', title: 'Passar o documento adiante', level: 3, check: 'script',
      task: `<p>Os documentos ganharam um <code>autor</code>, e a aplicação informa quem é o usuário em <code>app.usuario</code>, ao lado de <code>app.tenant_id</code>. O código inicial prepara a tabela: mantenha-o. Crie as policies para <code>c27_app</code>: todos do tenant leem todos os documentos dele; só o autor altera um documento, e pode até passá-lo a outro autor; nem ele pode levar o documento para outro tenant.</p>`,
      starter: `ALTER TABLE documentos ADD COLUMN autor text;
UPDATE documentos SET autor = CASE WHEN id % 2 = 0 THEN 'ana' ELSE 'bruno' END;
ALTER TABLE documentos ENABLE ROW LEVEL SECURITY;
-- crie as policies`,
      hints: [
        `São duas policies: uma <code>FOR SELECT</code> e uma <code>FOR UPDATE</code>.`,
        `No <code>UPDATE</code>, o <code>USING</code> olha a linha <strong>antes</strong> da mudança, e o <code>WITH CHECK</code>, a linha <strong>depois</strong>. Se você omite o segundo, o PostgreSQL repete o primeiro.`,
        `Antes, o autor tem de ser você. Depois, só o tenant precisa continuar o mesmo.`,
      ],
      solution: `ALTER TABLE documentos ADD COLUMN autor text;
UPDATE documentos SET autor = CASE WHEN id % 2 = 0 THEN 'ana' ELSE 'bruno' END;
ALTER TABLE documentos ENABLE ROW LEVEL SECURITY;

CREATE POLICY le_do_tenant ON documentos FOR SELECT TO c27_app
  USING (tenant_id = nullif(current_setting('app.tenant_id', true), '')::int);

CREATE POLICY autor_altera ON documentos FOR UPDATE TO c27_app
  USING (tenant_id = nullif(current_setting('app.tenant_id', true), '')::int
         AND autor = current_setting('app.usuario', true))
  WITH CHECK (tenant_id = nullif(current_setting('app.tenant_id', true), '')::int);`,
      verify: `SET LOCAL app.tenant_id = '2';
SET LOCAL app.usuario = 'ana';
SET ROLE c27_app;
DO $$
DECLARE n int;
BEGIN
  PERFORM set_config('t.le', (SELECT count(*) || ' documentos, tenant ' || min(tenant_id) || ' a ' || max(tenant_id) FROM documentos), true);
  UPDATE documentos SET titulo = 'da ana' WHERE id = 4;  GET DIAGNOSTICS n = ROW_COUNT;
  PERFORM set_config('t.seu', n::text, true);
  UPDATE documentos SET titulo = 'mexido' WHERE id = 7;  GET DIAGNOSTICS n = ROW_COUNT;
  PERFORM set_config('t.alheio', n::text, true);
  BEGIN
    UPDATE documentos SET autor = 'bruno' WHERE id = 10;  GET DIAGNOSTICS n = ROW_COUNT;
    PERFORM set_config('t.passa', n::text, true);
  EXCEPTION WHEN insufficient_privilege THEN PERFORM set_config('t.passa', 'recusado', true);
  END;
  BEGIN
    UPDATE documentos SET tenant_id = 3 WHERE id = 4;  GET DIAGNOSTICS n = ROW_COUNT;
    PERFORM set_config('t.muda', n::text, true);
  EXCEPTION WHEN insufficient_privilege THEN PERFORM set_config('t.muda', 'recusado', true);
  END;
  BEGIN
    UPDATE documentos SET tenant_id = 3;  GET DIAGNOSTICS n = ROW_COUNT;
    PERFORM set_config('t.todos', n::text, true);
  EXCEPTION WHEN insufficient_privilege THEN PERFORM set_config('t.todos', 'recusado', true);
  END;
END $$;
SELECT current_setting('t.le') AS leitura, current_setting('t.seu') AS altera_o_seu, current_setting('t.alheio') AS altera_o_alheio,
       current_setting('t.passa') AS passa_adiante, current_setting('t.muda') AS muda_de_tenant,
       current_setting('t.todos') AS muda_todos_sem_where;`,
      explain: `<p>Passar o documento adiante é o caso em que as duas metades precisam ser diferentes: antes da mudança o autor é a Ana, e depois já é o Bruno. Sem <code>WITH CHECK</code>, o PostgreSQL usaria o <code>USING</code> também na linha nova, e a Ana receberia <code>42501</code> ao entregar o próprio documento.</p><p>Com <code>WITH CHECK (true)</code>, a falha é difícil de ver. <code>UPDATE documentos SET tenant_id = 3 WHERE id = 4</code> ainda dá <code>42501</code>: o <code>WHERE</code> lê a tabela, e por isso a linha nova também tem de passar pela policy de leitura. Já <code>UPDATE documentos SET tenant_id = 3</code>, sem <code>WHERE</code>, não lê coluna nenhuma, e os cinco documentos da Ana vão para o tenant 3. A regra de escrita tem de estar no <code>WITH CHECK</code>.</p>`,
    })}
<div class="x-ex" id="c27-e11"`,
  },
  {
    find: `está obsoleto desde o 18.`,
    replace: `está obsoleto desde o 18, que avisa ao criar a senha; o 19 avisa também a cada entrada com ela.`,
  },
  {
    find: `Num <code>EXECUTE</code> simples, sem <code>RETURN QUERY</code>, o mesmo texto rodaria as duas instruções.</p>`,
    replace: `Num <code>EXECUTE</code> simples, sem <code>RETURN QUERY</code>, o mesmo texto rodaria as duas instruções. Na <a href="#c13-7">figura do capítulo 13</a> dá para digitar o termo e ver em que momento ele deixa de ser um valor.</p>`,
  },
];
