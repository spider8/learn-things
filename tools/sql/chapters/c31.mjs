// Capítulo 31, dialetos: o que o MySQL faz depois do commit implícito, as versões de 2026 e o ponto em que o
// MariaDB se afastou do MySQL.
import { drawing, svgFigure } from './marks.mjs';
export const edits = [
  {
    find: `<p>Este capítulo considera as versões correntes em 2026: <strong>PostgreSQL 18</strong>, <strong>MySQL 8.4 LTS</strong> (com notas sobre MariaDB quando ela diverge), <strong>SQLite 3.5x</strong> e <strong>SQL Server 2022</strong> (com notas sobre o 2025). Quando um recurso depende de versão, a versão aparece no texto, porque muito sistema em produção ainda roda MySQL 5.7 ou SQL Server 2016.</p>`,
    replace: `<p>Este capítulo descreve o <strong>PostgreSQL 18</strong>, o <strong>MySQL 8.4 LTS</strong> (com notas sobre MariaDB quando ela diverge), o <strong>SQLite 3.5x</strong> e o <strong>SQL Server 2022</strong> (com notas sobre o 2025). Em 2026 saíram a LTS seguinte do MySQL, a 9.7, em abril, e o PostgreSQL 19, em novembro. Quando um recurso depende de versão, a versão aparece no texto, porque muito sistema em produção ainda roda MySQL 5.7 ou SQL Server 2016.</p>
<p>Uma diferença entre os blocos deste capítulo: os exemplos de PostgreSQL rodam aqui, no servidor do app, e a saída é a que você vê. Os de MySQL, SQLite e SQL Server são para ler. O resultado nos comentários vem da documentação de cada banco, e você só confirma rodando no próprio.</p>`,
  },
  {
    find: `INSERT INTO ddl_teste VALUES (1);
ROLLBACK;                                      -- desfaz só o último INSERT
-- auditoria tem a linha 1 e ddl_teste existe (vazia).
`,
    replace: `INSERT INTO ddl_teste VALUES (1);              -- já gravado também: a transação acabou no CREATE
ROLLBACK;                                      -- não há o que desfazer
-- auditoria tem a linha 1, e ddl_teste existe, com a linha 1.
`,
  },
  {
    find: `<p>No SQLite, DDL é transacional (o catálogo é a tabela`,
    replace: `<p>O segundo <code>INSERT</code> é o que mais engana. O <code>CREATE TABLE</code> encerrou a transação, e o MySQL voltou ao modo de antes do <code>START TRANSACTION</code>, em geral o autocommit. Quem escreveu o script acha que ainda está protegido, mas cada comando seguinte é gravado na hora. Um script de migração que falha no meio fica pela metade, e o conserto é escrever cada passo para poder rodar de novo.</p>
<p>No SQLite, DDL é transacional (o catálogo é a tabela`,
  },
  {
    find: `O InnoDB faria o update “com sucesso” e perderia a alteração de B. Código`,
    replace: `O InnoDB do MySQL faria o update “com sucesso” e perderia a alteração de B. O do MariaDB fazia o mesmo até a 11.6.1; da 11.6.2 em diante, <code>innodb_snapshot_isolation</code> vem ligado, e o update falha com o erro 1020 e desfaz a transação. Código`,
  },
  {
    find: `<p>Um resumo para consulta rápida. Versões indicam`,
    replace: `<p>Um resumo para consulta rápida, de 2026, nas versões do cabeçalho. Versões indicam`,
  },
  {
    find: `Mas um pedido feito às 21h50 e pago às 00h00 cruzou uma meia-noite`,
    replace: `Mas o pedido 215, feito às 21h55 e pago às 00h05, cruzou uma meia-noite`,
  },
  {
    find: `<h3>Importação tolerante no PostgreSQL`,
    replace: `${drawing('one-insert-four-engines', 'O mesmo valor em quatro bancos',
  'PostgreSQL e SQLite foram executados. As respostas do MySQL e do SQL Server vêm da documentação deles.')}
<h3>Importação tolerante no PostgreSQL`,
  },
  {
    find: `<p>Dá para ver exatamente o que isso`,
    replace: `${drawing('replace-deletes-children', 'O que o REPLACE leva junto',
  'O REPLACE apaga e insere. O que apontava para a linha antiga vai embora com ela.')}
<p>Dá para ver exatamente o que isso`,
  },
  {
    find: `<p>O laboratório abaixo foi gravado num PostgreSQL 18 real`,
    replace: `<p>O <em>next-key lock</em> é a diferença que mais aparece numa migração. A sala 1 tem reservas às 9h, 11h e 14h, e a sessão A lê as três com <code>FOR UPDATE</code>:</p>
${drawing('gap-locks', 'O que uma leitura com trava prende',
  'Um banco trava as reservas; o outro, as reservas e os espaços vazios. O segundo evita fantasmas e atrapalha vizinhos. O que o InnoDB trava além das 9h e das 14h depende da versão, e a figura não mostra.')}
<p>O laboratório abaixo foi gravado num PostgreSQL 18 real`,
  },
  {
    find: svgFigure('Heap com índices versus índice clusterizado'),
    replace: `<p>As duas organizações, com as mesmas cinco linhas e os passos de cada busca, estão na <a href="#c23-6">figura do capítulo 23</a>. O SQLite se parece com o InnoDB: a tabela é uma B-tree pelo <code>rowid</code>. O SQL Server deixa escolher entre a tabela com índice clusterizado, que é o padrão ao criar a chave primária, e o heap.</p>`,
  },
  {
    find: `<aside class="callout callout-warn"><div class="callout-title"><span class="callout-kind">Armadilha</span><span class="callout-name">DATEDIFF não é`,
    replace: `<p>O pedido 215 da loja foi feito às 21h55 de 8 de novembro, em Brasília, e pago 2h10 depois. Quantos dias se passaram?</p>
${drawing('midnights-crossed', 'Dias, ou meias-noites', 'A duração é uma só. O número de meias-noites no caminho depende de onde fica a meia-noite. Arraste o pedido e troque o fuso.')}
<aside class="callout callout-warn"><div class="callout-title"><span class="callout-kind">Armadilha</span><span class="callout-name">DATEDIFF não é`,
  },
  {
    find: `No capítulo de ordem lógica vimos`,
    replace: `No <a href="#c04-4">capítulo 4</a> vimos`,
  },
];
