## Duas conexões, um arquivo

Até a parte 4, o laboratório tinha uma conexão só, e não havia ninguém por quem esperar. Um banco raramente é usado assim: um servidor web responde vários pedidos ao mesmo tempo, e cada um abre a sua própria conexão com o mesmo arquivo. A pergunta é o que cada uma vê enquanto as outras o mudam.

A regra que o SQLite segue no modo WAL é curta: quantos leitores houver, um escritor, e ninguém espera ninguém para ler. Um leitor que começa vê o banco como estava no último commit daquele momento, e continua vendo exatamente isso até terminar, quantos commits aconteçam nesse meio tempo. Isso se chama **isolamento por snapshot**.

## Um snapshot é um número

Como o log nunca grava por cima, toda versão de toda página confirmada desde o último recomeço continua lá, em ordem. Um snapshot só precisa lembrar onde o log terminava quando ele começou: a **marca** dele. Para ler uma página, ele procura o quadro mais novo daquela página até a marca; se não há nenhum, a página vem do arquivo do banco.

```figure snapshot-reads
O leitor A, com a marca 2, acha a página 2 no quadro 1 e a página 7 no arquivo do banco. O leitor B, com a marca 4, acha a página 2 no quadro 3 e a página 7 no quadro 4.
```

Os dois leitores dividem o mesmo arquivo e o mesmo índice de quadros. O que separa as visões deles é um único número cada, e é por isso que tirar um snapshot é tão barato. O Banco de bolso mostra isso. Rode `PRAGMA journal_mode = WAL`, e a escolha entre as conexões A e B aparece ao lado do campo de comando. Com um `BEGIN` na conexão A e um `INSERT` na conexão B, o `SELECT` de A continua com a contagem velha até o `COMMIT` dela. O laboratório tira o snapshot no `BEGIN`; o SQLite espera a primeira leitura depois dele, então um `INSERT` entre o `BEGIN` de A e o primeiro `SELECT` de A aparece lá e não aqui.

## Por que o checkpoint espera

Um leitor que não acha uma página na parte dele do log a lê do arquivo do banco. Isso só está certo se o arquivo do banco não guarda uma versão da página mais nova do que a marca do leitor. Um checkpoint que copiasse o quadro 4 para o arquivo do banco mudaria a página 7 debaixo do leitor A, que precisa ver a versão de antes.

Então um checkpoint só copia até a marca mais antiga entre os leitores abertos, e só recomeça o log quando ninguém o está lendo. Um leitor que fica aberto por muito tempo segura o log: ele cresce, e cada leitura procura num índice mais comprido. O SQLite tem o mesmo comportamento e o mesmo conselho: mantenha as transações de leitura curtas.

## Ocupado

Dois escritores ao mesmo tempo montariam cada um páginas novas a partir de uma visão que o outro está mudando, e o último commit apagaria o primeiro sem aviso. Por isso há um escritor por vez, e um segundo recebe `database is locked`, o `SQLITE_BUSY` do SQLite.

Há um caso mais sutil. O leitor A começou na marca 2, alguém fez commit dos quadros 3 e 4, e agora A quer escrever. Ninguém mais está escrevendo, mas a visão de A é velha: se ele escrevesse agora, as páginas novas dele seriam montadas a partir de versões que já não são as mais novas. O SQLite recusa isso também, com o mesmo erro (`SQLITE_BUSY_SNAPSHOT`, no detalhe). O único caminho é terminar a transação e começar de novo a partir de um snapshot novo. No Banco de bolso, uma conexão que recebe ocupado dentro de um `BEGIN` mantém a transação aberta para leitura; o `ROLLBACK` a termina, e o próximo comando começa do commit mais novo.

## O que as peças não fazem

Todas as conexões aqui moram num programa só, então a lista de leitores e o escritor podem ser campos simples do `Wal`. As conexões do SQLite costumam ser processos separados, e elas dividem esse estado por um pequeno arquivo mapeado na memória, o `-shm`, com travas em bytes dele no lugar de campos. As regras são as mesmas, e a parte 5 monta o encanamento: o `-shm` no formato do SQLite, dividido com um `sqlite3` de verdade em outro processo.

O PostgreSQL também dá um snapshot para cada transação, mas guarda versões velhas de linhas na própria tabela em vez de versões velhas de páginas num log, e deixa vários escritores trabalharem ao mesmo tempo, conferindo conflitos linha a linha. O curso de SQL mostra isso nos capítulos 18 e 19.
