<h1 align="center">SQL a fundo</h1>

<p align="center"><em>da consulta ao disco</em></p>

<p align="center"><a href="README.md">English</a> · <strong>Português</strong></p>

<p align="center">
Um curso de SQL que roda num PostgreSQL 18 de verdade, do modelo relacional a índices, planos, MVCC e locks.<br>
Cada exemplo do texto executa no banco do curso, cada exercício é corrigido contra uma solução de referência,<br>
e os laboratórios mostram o planner e duas transações concorrentes por dentro.
</p>

<p align="center">
  <img src="https://img.shields.io/badge/macOS-26%2B-black?logo=apple" alt="macOS 26+">
  <img src="https://img.shields.io/badge/Swift-6.2-F05138?logo=swift&logoColor=white" alt="Swift 6.2">
  <img src="https://img.shields.io/badge/SwiftUI-Liquid%20Glass-0A84FF" alt="SwiftUI">
  <img src="https://img.shields.io/badge/PostgreSQL-18-4169E1?logo=postgresql&logoColor=white" alt="PostgreSQL 18">
</p>

Parte do [Learn Things](../../../README.pt-BR.md), dez cursos práticos num app de macOS.

![Capítulo 5, JOINs a fundo: a primeira seção, com uma figura do produto e do filtro, e as seções e os exercícios do capítulo no painel](../../screenshots/pt-BR/sql.png)

## O que tem dentro

- **Um guia de 33 capítulos em 8 partes**, com 356 seções, do modelo relacional e da DDL ao storage, às B+trees, ao catálogo do sistema, à replicação e ao OLAP.
- **1.449 exemplos executáveis** no texto, cada um com **Executar** e, quando tem uma consulta para medir, **Explicar plano**.
- **755 exercícios dentro dos capítulos**, 721 deles corrigidos automaticamente, mais **150 perguntas** com o porquê da resposta certa e 31 laboratórios gravados com duas ou três sessões.
- **154 figuras**, 149 delas para mexer: divida uma folha de B+tree, compacte uma LSM-tree, ponha em ordem as colunas de um índice, perca a resposta de um commit, passe a liderança de um servidor a outro.
- **34 exercícios de prática** em 4 módulos, com 179 testes que comparam o seu resultado, o estado do banco ou o plano com os da solução de referência.
- **Plano de execução:** o `EXPLAIN (ANALYZE, BUFFERS)` desenhado como árvore, com índices e parâmetros do planner que você desliga e liga.
- **Lab de concorrência:** duas sessões reais nas mesmas linhas, 5 roteiros nos três níveis de isolamento, e um modo livre.
- **Editor de consultas** e **Esquema da loja**, os dois sobre a `loja`, o banco de exemplo do curso: 8 tabelas, 13 extensões.

As tabelas e colunas da `loja` têm nomes em português nos dois idiomas, porque o SQL dos exemplos e dos exercícios é o mesmo; em inglês, a tela do esquema diz o que cada tabela guarda.

## O guia

Os capítulos são escritos para ser lidos. O corpo fica numa coluna de leitura com serifa; código, figuras e tabelas ocupam a largura toda. O painel da direita lista as seções do capítulo e os exercícios dele, com o que você já resolveu.

| Parte | Capítulos | Exemplos | Exercícios |
| --- | --- | --- | --- |
| Fundamentos | Modelo relacional, DDL, DML, a ordem lógica de execução | 198 | 94 |
| Consultas avançadas | JOINs, agregação, subqueries e CTEs, window functions, operações de conjunto, JSONB, arrays, busca textual e ranges | 295 | 164 |
| Modelagem | Normalização, padrões de modelagem, antipatterns | 140 | 87 |
| Performance | Índices, o planner e o EXPLAIN, otimização prática, particionamento e sharding | 189 | 94 |
| Concorrência e transações | ACID e níveis de isolamento, MVCC, locks | 86 | 53 |
| Internals de um SGBD | O caminho de uma query, storage (páginas, heap, TOAST, WAL), B+tree, LSM e colunar, modelos de execução e algoritmos de join, o catálogo do sistema | 258 | 117 |
| Programabilidade e operação | Funções, procedures e triggers, views, segurança, migrations sem downtime, replicação e backup, SQL na aplicação | 198 | 96 |
| Ecossistema | Dialetos (PostgreSQL, MySQL, SQLite, SQL Server), o mundo analítico (OLAP) | 85 | 50 |

O selo de cada exemplo diz o que acontece com o que ele muda: *desfeito ao final* (a maioria roda entre `BEGIN` e `ROLLBACK`, então dá para editar e rodar de novo à vontade), *grava no banco* (termina em `COMMIT`, e **Banco ▸ Restaurar o banco loja…** devolve tudo) ou *o script controla a transação* (o script tem `BEGIN`/`COMMIT` próprios ou um comando que não roda em transação). Se você puser num exemplo *desfeito ao final* algo que um rollback não desfaz, como um `VACUUM`, ele roda numa cópia descartável da `loja`, e o resultado avisa. 184 exemplos terminam de propósito num erro, e o cartão diz qual. Os capítulos que precisam de tabelas próprias rodam no próprio schema, com a `loja` logo atrás no `search_path`.

Os laboratórios dos capítulos 18 a 20 (níveis de isolamento, MVCC, locks) e de alguns capítulos seguintes são gravações das sessões A, B e às vezes C no mesmo banco. **Reproduzir** ou **Próximo passo** os repassa um comando por vez, com o que cada sessão viu e quem esperou por quem.

## Exercícios no texto

![Clientes e pedidos pagos, um exercício do capítulo 5: o enunciado, o código inicial no editor, Verificar, as dicas e Ver solução](../../screenshots/pt-BR/courses/sql/guide-exercise.png)

Cada exercício de um capítulo tem enunciado, dificuldade de 1 a 3, dicas que se abrem uma de cada vez e a solução, que pergunta antes de aparecer. **Verificar** (⌘↩ no editor) corrige de um de quatro jeitos: as linhas da sua consulta contra as da solução (459 exercícios), o estado do banco depois do seu script, conferido por uma consulta de verificação (129), os nós do plano que o `EXPLAIN` dá para uma consulta-alvo (62), ou o erro que o enunciado pede para provocar, pelo SQLSTATE (71). Os outros 34 são abertos e têm **Marcar como feito**. As perguntas pedem uma resposta e depois mostram o porquê.

## Prática

![Pedidos por cliente, inclusive zero, rodado com o código inicial: os quatro testes falham, e o primeiro mostra lado a lado as linhas esperadas e as obtidas](../../screenshots/pt-BR/courses/sql/exercise.png)

Os exercícios de prática ficam na barra lateral, em **Exercícios**. O painel da direita traz o enunciado, as colunas esperadas e se a ordem das linhas conta, como os testes rodam, o trecho do guia que trata do assunto e três dicas; as setas da barra levam ao exercício anterior e ao próximo, e o olho abre a solução. **Testar** (⌘↩) roda todos os testes, cada um no próprio cenário: o banco original, ou um setup que cria um cliente sem pedidos, cancela todos os pedidos de um cliente e assim por diante. Um teste que falha mostra lado a lado as linhas esperadas e as obtidas, com o que falta, o que sobra e onde a ordem diverge pela primeira vez. **Experimentar** roda o seu código no cenário de um teste e mostra a saída inteira e o plano. Num Mac com Apple Intelligence, **Explicar**, ao lado de uma falha, pede ao modelo do próprio Mac que diga o que deu errado.

| Módulo | Exercícios | Testes | Alguns deles |
| --- | --- | --- | --- |
| Fundamentos de consulta | 9 | 42 | Estoque baixo, Sem o cupom de boas-vindas, Pedidos por cliente, inclusive zero |
| Consultas avançadas | 11 | 43 | Os mais vendidos de cada categoria, Organograma, Meses seguidos de compra |
| Escrita e modelagem | 8 | 66 | Placar de vendas com UPSERT, Tabela de cupons com regras, Reservas que não se sobrepõem |
| Performance | 6 | 28 | Extrato só pelo índice, Deixe a coluna em paz, Próxima página sem OFFSET |

Os testes comparam as linhas do resultado (97), o estado que o seu código deixou (32), o que o banco aceita ou recusa depois dele (39), o plano (9) e o número de comandos (2). O módulo de Performance roda nas tabelas do capítulo 16, com 120.000 vendas e 20.000 usuários, e o plano só muda quando o índice está certo.

## Plano de execução

![Plano de execução da consulta de exemplo: a árvore de nós com linhas estimadas e reais e o tempo, e os índices e parâmetros do planner no painel](../../screenshots/pt-BR/courses/sql/plan.png)

O **Plano de execução** mede uma consulta com `EXPLAIN (ANALYZE, BUFFERS)` e desenha a árvore para ser lida de dentro para fora. Cada nó mostra as linhas estimadas e as reais, quantas vezes rodou, o tempo só dele e o acumulado, e marca a estimativa errada por 10× ou mais. O painel lista os índices das tabelas que a consulta lê, cada um com um botão de ligar e desligar, e ajusta `work_mem`, `random_page_cost` e cinco `enable_*` (hash join, merge join, nested loop, leitura sequencial, index scan). Tudo vale por `SET LOCAL` numa transação desfeita ao final, então o índice desligado volta sozinho.

## Lab de concorrência

![Lab de concorrência no roteiro Venda do mesmo produto: a sessão B espera o lock que A segura, com as versões da linha lidas da página da tabela](../../screenshots/pt-BR/courses/sql/concurrency.png)

Duas conexões reais ao PostgreSQL do curso executam um roteiro passo a passo, no nível de isolamento que você escolher: READ COMMITTED, REPEATABLE READ ou SERIALIZABLE. Quando uma sessão trava, o laboratório pergunta ao `pg_blocking_pids` quem segura o lock, e **Ver pg_locks** lista os locks das duas sessões. Abaixo da linha do tempo, as versões da linha vêm direto da página da tabela pelo `pageinspect`, com `xmin`, `xmax` e `ctid`, inclusive as que nenhuma sessão enxerga mais.

| Roteiro | O que acontece | Capítulo |
| --- | --- | --- |
| Venda do mesmo produto | dois `UPDATE`s na mesma linha: o segundo espera | Locks |
| Atualização perdida | as duas leem o estoque, fazem a conta na aplicação e gravam | ACID e níveis de isolamento |
| Leitura não repetível | o mesmo `SELECT` duas vezes na mesma transação, com uma reposição no meio | MVCC |
| Write skew | cada sessão confere uma regra e desativa um produto diferente | ACID e níveis de isolamento |
| Deadlock | A trava o produto 1, B trava o produto 2, e cada uma pede o da outra | Locks |

Os roteiros gravam de verdade na `loja`; quando um termina ou recomeça, e quando você sai do app, o laboratório devolve os valores originais. No modo **Livre** você escreve as duas sessões, e o que você gravar com `COMMIT` fica.

## Editor de consultas e esquema da loja

O **Editor de consultas** roda SQL na `loja` com destaque de sintaxe, desfazendo tudo ao final ou gravando. Os seus `BEGIN`, `COMMIT`, `ROLLBACK` e savepoints valem: quando desfazer tudo ao final esconderia o que eles fazem, como numa troca de nível de isolamento, o script roda numa cópia, e um `BEGIN` sem `COMMIT` ganha um aviso. **Explicar** mede o plano da última consulta. O painel lista as tabelas com colunas e chaves (um clique põe o nome no editor) e guarda os últimos 15 scripts executados.

![Diagrama do esquema da loja: as oito tabelas e as chaves estrangeiras entre elas](../../screenshots/pt-BR/courses/sql/schema.png)

O **Esquema da loja** lê o catálogo: de cada tabela, as colunas, as chaves, os índices com a DDL, as constraints, as tabelas que a referenciam, o tamanho em disco e uma amostra dos dados, além das tabelas dos schemas dos capítulos. A aba **Diagrama** desenha as tabelas e as chaves estrangeiras.

## O PostgreSQL do curso

Na primeira vez que você abre o curso, ele cria um cluster próprio com o `postgres` do Homebrew, em `~/Library/Application Support/LearnThings/sql`, carrega a `loja` e as extensões e mostra o andamento na barra lateral. O servidor escuta só num socket Unix, sem porta TCP, então não interfere em nenhum outro PostgreSQL que você use, e para quando você sai do app. Ele roda sem workers paralelos, sem JIT e sem autovacuum, para que planos e estatísticas batam com o que o texto diz. A correção nunca roda na sua `loja`: ela usa a `loja_correcao`, uma cópia feita de um template com `STRATEGY FILE_COPY` e trocada depois de cada correção. **Banco ▸ Interromper a consulta** (⌘.) para uma consulta que não termina.

Quando uma versão nova do app monta esses bancos de outro jeito, ela os refaz na primeira vez que você abre o curso. O que você tinha gravado na `loja` volta ao original; as suas respostas e o seu progresso ficam.

## Como é conferido

Os `SQLCoreTests` sobem um PostgreSQL só deles, em `~/Library/Caches/LearnThings/sql-tests`, longe do banco de quem estuda. Eles conferem que:

- nos dois idiomas, a solução de cada exercício de prática passa em todos os testes e nenhum código inicial passa;
- 103 respostas erradas plausíveis, pelo menos duas por exercício de prática, falham em algum teste;
- nos dois idiomas, cada exercício corrigido do texto passa com a própria solução, e nenhum aceita `SELECT 1`, o código inicial intocado ou o resultado da solução sem a primeira linha;
- 942 respostas erradas plausíveis desses exercícios são recusadas, e 694 respostas certas escritas de outro jeito são aceitas, pelo menos duas para cada exercício corrigido por script, plano ou erro;
- os 1.449 exemplos rodam sem erro, ou terminam no SQLSTATE que anunciam;
- o guia em inglês tem os mesmos capítulos, blocos, ids e SQL que o português, os roteiros de concorrência têm os mesmos passos, e os links entre capítulos levam a algum lugar;
- um script com comandos de transação dá os mesmos resultados, erros e estado de transação no app e numa conexão direta;
- os números das figuras saem do servidor ou das funções dele;
- a divisão de scripts em comandos, a comparação de resultados, o cancelamento e a carga da libpq funcionam.

```bash
swift test --filter SQLCoreTests
```

O texto em inglês é uma fonte à parte, conferida com o trecho em português de onde cada tradução veio: se um deles mudou, a conferência o lista como velho e o build do inglês para.

```bash
node tools/sql/i18n.mjs check
```

## Como é feito

- [`Sources/SQLCore`](../../../Sources/SQLCore) sobe o servidor e as conexões, divide os scripts, corrige e carrega o conteúdo. Abre a libpq do Homebrew com `dlopen`, então o app compila e abre sem o PostgreSQL instalado.
- [`Sources/SQLUI`](../../../Sources/SQLUI) tem as telas: capítulos, exercícios, o plano, o laboratório de concorrência, o editor e o esquema.
- [`Resources/sql`](../../../Resources/sql) guarda o guia, os exercícios, os laboratórios e os roteiros em `pt/` e `en/`, e o `database.json` com a carga da `loja` e o setup de cada capítulo.
- O conteúdo em português vem de dois HTML de origem em [`tools/sql/sources`](../../../tools/sql/sources). O guia foi escrito para o PGlite, o PostgreSQL que roda no navegador; o [`tools/sql/native.mjs`](../../../tools/sql/native.mjs) troca os trechos que seriam falsos num servidor de verdade, cada um com a contagem exata de ocorrências, e o extrator grava os JSON:

```bash
node tools/sql/extract.mjs
```
