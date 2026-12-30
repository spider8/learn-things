// Capítulo 25, funções e triggers: o preço da auditoria por instrução ao lado do preço por linha, e onde a
// lógica deve morar.
import { drawing, exercise } from './marks.mjs';

export const edits = [
  {
    find: `aproximam o banco do <em>wraparound</em>. Regra prática:`,
    replace: `aproximam o banco do <em>wraparound</em>. Até o PostgreSQL 16, a área de memória desse SLRU era fixa, de 32 páginas. Desde o 17 ela se ajusta com <code>subtransaction_buffers</code>, o que empurra o limite para mais longe e não o tira. Regra prática:`,
  },
  {
    find: `<div class="x-title">Trigger vazio, custo real</div>`,
    replace: `<div class="x-title">Um trigger vazio, um por linha e um por instrução</div>`,
  },
  {
    find: `CREATE TRIGGER nada BEFORE INSERT ON carga_b FOR EACH ROW EXECUTE FUNCTION tg_nada();

EXPLAIN (ANALYZE, COSTS OFF, BUFFERS OFF)
INSERT INTO carga_a SELECT g, g FROM generate_series(1, 30000) g;

EXPLAIN (ANALYZE, COSTS OFF, BUFFERS OFF)
INSERT INTO carga_b SELECT g, g FROM generate_series(1, 30000) g;`,
    replace: `CREATE TRIGGER nada BEFORE INSERT ON carga_b FOR EACH ROW EXECUTE FUNCTION tg_nada();

-- a mesma auditoria de dois jeitos: uma cópia de cada linha em carga_aud
CREATE TABLE carga_c (id int, v int);
CREATE TABLE carga_d (id int, v int);
CREATE TABLE carga_aud (id int, v int, em timestamptz);
CREATE FUNCTION tg_por_linha() RETURNS trigger LANGUAGE plpgsql AS $$ BEGIN
  INSERT INTO carga_aud VALUES (NEW.id, NEW.v, now());
  RETURN NULL;
END $$;
CREATE FUNCTION tg_por_instrucao() RETURNS trigger LANGUAGE plpgsql AS $$ BEGIN
  INSERT INTO carga_aud SELECT id, v, now() FROM novas;
  RETURN NULL;
END $$;
CREATE TRIGGER por_linha AFTER INSERT ON carga_c FOR EACH ROW EXECUTE FUNCTION tg_por_linha();
CREATE TRIGGER por_instrucao AFTER INSERT ON carga_d
  REFERENCING NEW TABLE AS novas FOR EACH STATEMENT EXECUTE FUNCTION tg_por_instrucao();

EXPLAIN (ANALYZE, COSTS OFF, BUFFERS OFF)
INSERT INTO carga_a SELECT g, g FROM generate_series(1, 30000) g;

EXPLAIN (ANALYZE, COSTS OFF, BUFFERS OFF)
INSERT INTO carga_b SELECT g, g FROM generate_series(1, 30000) g;

EXPLAIN (ANALYZE, COSTS OFF, BUFFERS OFF)
INSERT INTO carga_c SELECT g, g FROM generate_series(1, 30000) g;

EXPLAIN (ANALYZE, COSTS OFF, BUFFERS OFF)
INSERT INTO carga_d SELECT g, g FROM generate_series(1, 30000) g;`,
  },
  {
    find: `<p>Compare o <code>Execution Time</code> dos dois e a linha <code>Trigger nada: time=… calls=30000</code>. Um trigger que não faz nada já tem custo mensurável; um que faz um <code>UPDATE</code> em outra tabela multiplica o trabalho de cada linha inserida. Para cargas`,
    replace: `<p>Compare o <code>Execution Time</code> e a linha do trigger em cada plano. <code>Trigger nada</code> não faz coisa alguma e já custa quase tanto quanto a carga inteira sem trigger. <code>Trigger por_linha</code> tem <code>calls=30000</code>, uma chamada e um <code>INSERT</code> por linha, e é onde vai a maior parte do tempo. <code>Trigger por_instrucao</code> grava a mesma auditoria com <code>calls=1</code> e costuma levar metade desse tempo ou menos. Rode duas ou três vezes, porque a medida oscila com o que mais a máquina estiver fazendo. É mais barato, não é de graça: as 30 mil linhas continuam sendo gravadas duas vezes, e a <em>transition table</em> ocupa memória até o fim da instrução.</p>
<p>Para cargas`,
  },
  {
    find: `<p>E quando usar: auditoria,`,
    replace: `<p>Quando a dúvida é entre constraint, trigger, função, procedure e aplicação, comece pelo que a regra precisa garantir. Cada escolha perde alguma coisa:</p>
<div class="tbl-wrap"><table>
<thead><tr><th>A regra…</th><th>Onde pôr</th><th>O que se perde</th></tr></thead>
<tbody>
<tr><td>vale para qualquer cliente que escreve no banco</td><td>constraint; se ela não consegue expressar a regra, trigger</td><td>o erro chega com um código do banco, e a aplicação tem de traduzi-lo</td></tr>
<tr><td>junta vários comandos, com uma ida à rede entre eles</td><td>função chamada pela aplicação</td><td>o código mora no banco, e a versão nova da função e a da aplicação têm de conviver no deploy</td></tr>
<tr><td>processa milhões de linhas em lotes, com <code>COMMIT</code> no meio</td><td>procedure</td><td>a operação deixa de ser tudo ou nada, e precisa saber recomeçar</td></tr>
<tr><td>fala com o mundo de fora, ou muda toda semana</td><td>aplicação</td><td>quem escreve direto no banco não passa por ela</td></tr>
</tbody>
</table></div>
<p>E quando usar trigger: auditoria,`,
  },
  {
    find: `<div class="x-example" id="c25-x39"`,
    replace: `${drawing('trigger-timeline', 'Quando cada trigger roda',
      'BEFORE decide a linha, na hora dela. AFTER espera a instrução acabar. Nada disso espera o COMMIT, a não ser que você peça.')}
<div class="x-example" id="c25-x39"`,
  },
  {
    find: `<p>Para contar chamadas sem inundar a tela de mensagens, a função abaixo`,
    replace: `${drawing('volatility-calls', 'Quantas vezes a função roda',
  'A promessa decide quantas vezes a função roda: por linha, por comando ou uma vez no plano. O PostgreSQL acredita, não confere.')}
<p>Para contar chamadas sem inundar a tela de mensagens, a função abaixo`,
  },
  {
    find: `<div class="x-ex" id="c25-e17"`,
    replace: `${exercise({
      id: 'c25-e18', title: 'A mesma regra, com duas conexões', level: 3, check: 'script',
      task: `<p>O trigger do exercício “Regra entre linhas” conta os movimentos e decide. Com duas transações ao mesmo tempo, as duas contam 2, as duas deixam passar, e a conta fica com 4. O código inicial traz o trigger: mude a função para que a segunda transação <strong>espere</strong> a primeira antes de contar, travando a linha da conta. Depois insira um movimento <code>'pix'</code> de valor 10 na conta 2.</p>`,
      starter: `CREATE FUNCTION tg_limite_descricao() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  IF (SELECT count(*) FROM movimentos
      WHERE conta_id = NEW.conta_id AND descricao = NEW.descricao) >= 3 THEN
    RAISE EXCEPTION 'limite' USING ERRCODE = 'LJ003';
  END IF;
  RETURN NEW;
END $$;

CREATE TRIGGER limite_descricao BEFORE INSERT ON movimentos
FOR EACH ROW EXECUTE FUNCTION tg_limite_descricao();`,
      hints: [
        `Travar as linhas de <code>movimentos</code> não basta: a que vai causar o problema ainda não existe. O que as duas transações têm em comum é a conta.`,
        `<code>PERFORM 1 FROM contas WHERE id = NEW.conta_id FOR UPDATE;</code>, antes do <code>IF</code>.`,
      ],
      solution: `CREATE FUNCTION tg_limite_descricao() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  PERFORM 1 FROM contas WHERE id = NEW.conta_id FOR UPDATE;
  IF (SELECT count(*) FROM movimentos
      WHERE conta_id = NEW.conta_id AND descricao = NEW.descricao) >= 3 THEN
    RAISE EXCEPTION 'limite' USING ERRCODE = 'LJ003';
  END IF;
  RETURN NEW;
END $$;

CREATE TRIGGER limite_descricao BEFORE INSERT ON movimentos
FOR EACH ROW EXECUTE FUNCTION tg_limite_descricao();

INSERT INTO movimentos (conta_id, valor, descricao) VALUES (2, 10, 'pix');`,
      verify: `SELECT c.id, c.xmax::text = pg_current_xact_id()::xid::text AND h.t_infomask & 80 = 64 AS linha_travada,
       (SELECT regexp_instr(lower(prosrc), 'for\\s+(no\\s+key\\s+)?update') < regexp_instr(lower(prosrc), 'from\\s+(c25\\.)?movimentos')
        FROM pg_proc WHERE oid = 'tg_limite_descricao'::regproc) AS trava_antes_de_contar,
       (SELECT count(*) FROM movimentos WHERE conta_id = 2 AND descricao = 'pix' AND valor = 10) AS inseridos
FROM contas c, heap_page_items(get_raw_page('contas', 0)) h
WHERE c.id = 2 AND h.t_ctid = c.ctid AND h.lp = (c.ctid::text::point)[1];`,
      explain: `<p>A segunda transação para no <code>FOR UPDATE</code> até a primeira confirmar. Só então ela conta, e em <code>READ COMMITTED</code> o <code>SELECT</code> seguinte tira uma foto nova e vê o movimento que acabou de entrar. A ordem importa: contar antes de travar volta ao problema do começo. A chave estrangeira já trava a conta, mas com <code>FOR KEY SHARE</code>, que duas transações seguram ao mesmo tempo, e por isso não serve de fila. O preço é que todas as inserções de uma conta passam a andar uma de cada vez. Contas diferentes não se esperam.</p>`,
    })}
<div class="x-ex" id="c25-e17"`,
  },
  {
    find: `e capturar o erro faz <code>ROLLBACK TO SAVEPOINT</code>.`,
    replace: `e capturar o erro faz <code>ROLLBACK TO SAVEPOINT</code> (a pilha de savepoints está desenhada no <a href="#c18-2">capítulo 18</a>).`,
  },
  {
    find: `com dependências registradas em <code>pg_depend</code>: o banco`,
    replace: `com dependências registradas em <code>pg_depend</code>, como o <a href="#c33-4">capítulo 25</a> mostrou: o banco`,
  },
  {
    find: `problema de segurança no capítulo de views`,
    replace: `problema de segurança no <a href="#c26-5">capítulo 27</a>`,
  },
  {
    find: `do capítulo de isolamento)`,
    replace: `do <a href="#c18-8">capítulo 18</a>)`,
  },
  {
    find: `Cada backend guarda no seu <code>PGPROC</code> um cache de até 64 subxids ativos (<code>PGPROC_MAX_CACHED_SUBXIDS</code>). Passou disso, o cache “transborda” e qualquer sessão que precise verificar visibilidade de uma tupla daquela transação tem de consultar o SLRU <code>pg_subtrans</code>, que é protegido por locks leves.`,
    replace: `O <a href="#c18-2">capítulo 18</a> mostrou o limite de 64 subxids: passou disso, as outras sessões têm de consultar o SLRU <code>pg_subtrans</code>, que é protegido por locks leves.`,
  },
  {
    find: ` Até o PostgreSQL 16, a área de memória desse SLRU era fixa, de 32 páginas. Desde o 17 ela se ajusta com <code>subtransaction_buffers</code>, o que empurra o limite para mais longe e não o tira.`,
    replace: ``,
  },
  // c25-e2: a função de três argumentos é do 12, e só o 16 a declarou IMMUTABLE (notas da versão 16)
  {
    find: `a versão com três argumentos (PG 12+), <code>date_trunc('day', criado_em, 'America/Sao_Paulo')</code>, é <code>IMMUTABLE</code> porque o fuso vem do argumento (confira em <code>pg_proc</code>), e <code>date_trunc('day', criado_em AT TIME ZONE 'America/Sao_Paulo')</code> também é.`,
    replace: `na versão com três argumentos, <code>date_trunc('day', criado_em, 'America/Sao_Paulo')</code>, o fuso vem do argumento. Ela existe desde o PostgreSQL 12, mas só é <code>IMMUTABLE</code> desde o 16 (confira em <code>pg_proc</code>): num servidor de 12 a 15, este índice dá o mesmo <code>42P17</code>. A outra, <code>date_trunc('day', criado_em AT TIME ZONE 'America/Sao_Paulo')</code>, é <code>IMMUTABLE</code> em qualquer versão.`,
  },
];
