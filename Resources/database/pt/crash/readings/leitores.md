## Duas conexões, um arquivo

Até a parte 4, o laboratório tinha uma conexão só, e não havia ninguém por quem esperar. Um banco raramente é usado assim: um servidor web responde vários pedidos ao mesmo tempo, e cada um abre a sua própria conexão com o mesmo arquivo. A pergunta é o que cada uma vê enquanto as outras o mudam.

A regra que o SQLite segue no modo WAL é curta: quantos leitores houver, um escritor, e ninguém espera ninguém para ler. Um leitor que começa vê o banco como estava no último commit daquele momento, e continua vendo exatamente isso até terminar, quantos commits aconteçam nesse meio tempo. Isso se chama **isolamento por snapshot**.

## Um snapshot é um número

Como o log nunca grava por cima, toda versão de toda página confirmada desde o último recomeço continua lá, em ordem. Um snapshot só precisa lembrar onde o log terminava quando ele começou: a **marca** dele. Para ler uma página, ele procura o quadro mais novo daquela página até a marca; se não há nenhum, a página vem do arquivo do banco. Num log com as páginas 2, 5, 2 e 7, um leitor A com a marca 2 acha a página 2 no quadro 1 e a página 7 no arquivo do banco. Um leitor B com a marca 4 acha a página 2 no quadro 3 e a página 7 no quadro 4.

Os dois leitores dividem o mesmo arquivo e o mesmo índice de quadros. O que separa as visões deles é um único número cada, e é por isso que tirar um snapshot é tão barato. O Banco de bolso mostra isso. Rode `PRAGMA journal_mode = WAL`, e a escolha entre as conexões A e B aparece ao lado do campo de comando. Com um `BEGIN` na conexão A e um `INSERT` na conexão B, o `SELECT` de A continua com a contagem velha até o `COMMIT` dela. O laboratório tira o snapshot no `BEGIN`; o SQLite espera a primeira leitura depois dele, então um `INSERT` entre o `BEGIN` de A e o primeiro `SELECT` de A aparece lá e não aqui.

## Por que o checkpoint espera

Um leitor que não acha uma página na parte dele do log a lê do arquivo do banco. Isso só está certo se o arquivo do banco não guarda uma versão da página mais nova do que a marca do leitor. Um checkpoint que copiasse o quadro 4 para o arquivo do banco mudaria a página 7 debaixo do leitor A, que precisa ver a versão de antes.

Então um checkpoint só copia até a marca mais antiga entre os leitores abertos, e só recomeça o log quando ninguém o está lendo.

```figure snapshot-timeline
Dois leitores com marcas 2 e 4 e um checkpoint no meio: cada um lê até a sua marca, e a cópia para na mais antiga.
```

Um leitor que fica aberto por muito tempo segura o log, um problema conhecido como **checkpoint starvation**. Imagine um relatório que abre uma transação de manhã e a esquece aberta por 24 horas, enquanto o resto do sistema faz mil transações de três páginas por hora. São 72.000 quadros de 4.120 bytes, um log de 297 MB para um banco que pode ter 1 MB, e toda leitura procura num índice desse tamanho. O conselho da documentação do SQLite é manter as transações de leitura curtas.

## Ocupado

Dois escritores ao mesmo tempo montariam cada um páginas novas a partir de uma visão que o outro está mudando, e o último commit apagaria o primeiro sem aviso. Por isso há um escritor por vez, e um segundo recebe `database is locked`, o `SQLITE_BUSY` do SQLite.

Há um caso mais sutil. O leitor A começou na marca 2, alguém fez commit dos quadros 3 e 4, e agora A quer escrever. Ninguém mais está escrevendo, mas a visão de A é velha: se ele escrevesse agora, as páginas novas dele seriam montadas a partir de versões que já não são as mais novas. O SQLite recusa isso também, com o mesmo erro (`SQLITE_BUSY_SNAPSHOT`, no detalhe). O único caminho é terminar a transação e começar de novo a partir de um snapshot novo. No Banco de bolso, uma conexão que recebe ocupado dentro de um `BEGIN` mantém a transação aberta para leitura; o `ROLLBACK` a termina, e o próximo comando começa do commit mais novo.

Esperar só resolve parte disso. Com um **tempo de espera** (*busy timeout*) configurado, o SQLite espera o outro escritor terminar e tenta de novo, desde que a transação ainda não tenha lido nada. Depois da primeira leitura ele recusa na hora: quando o outro terminar, a visão desta já vai estar velha, e o tempo não faz um snapshot ficar novo. Para uma transação que vai ler e depois gravar, a saída é o `BEGIN IMMEDIATE`. Ela pega a vez de escrever antes de ler, e o único erro que pode ouvir é o que se resolve esperando.

## O que o snapshot impede, e o que não

Os problemas de duas transações ao mesmo tempo têm nome, e a marca resolve quase todos. Uma **leitura suja** vê o que outra transação gravou e ainda não confirmou, e aqui ela não acontece porque um quadro sem commit fica depois de toda marca. Uma **leitura não repetível** é a mesma linha com dois valores na mesma transação, e um **fantasma** é uma linha que aparece quando a mesma pergunta é feita de novo. Nenhum dos dois acontece, porque a marca não anda. A atualização perdida, da leitura sobre transações, é recusada pela regra da visão velha, desde que a leitura e a gravação estejam na mesma transação.

Sobra um, o ***write skew***. Dois médicos estão de plantão, e a regra do hospital é que fique pelo menos um. Cada um abre uma transação, conta dois no próprio snapshot e tira a si mesmo da lista. São linhas diferentes, então nenhum gravou por cima do outro, e cada transação sozinha respeita a regra. As duas juntas deixam o plantão vazio.

```figure write-skew
Cada transação está certa sozinha e as duas juntas quebram a regra; o SQLite recusa a segunda.
```

O snapshot sozinho deixa isso passar. O nível `REPEATABLE READ` do PostgreSQL, que é isolamento por snapshot, confirma as duas transações e não sobra ninguém. O SQLite recusa a segunda, porque a regra da visão velha dele não pergunta que linhas mudaram: qualquer commit depois da marca já impede de escrever. O resultado é sempre igual ao de alguma ordem em que as transações rodassem uma de cada vez. Isso se chama **serializável**, o nível mais forte, e o preço aqui é ter um escritor por vez no arquivo inteiro. O nível `SERIALIZABLE` do PostgreSQL chega lá sem esse limite: ele anota o que cada transação leu e cancela uma das duas no `COMMIT`.

## O que as peças não fazem

Todas as conexões aqui moram num programa só, então a lista de leitores e o escritor podem ser campos simples do `Wal`. As conexões do SQLite costumam ser processos separados, e elas dividem esse estado por um pequeno arquivo mapeado na memória, o `-shm`, com travas em bytes dele no lugar de campos. As regras são as mesmas, e a parte 5 monta o encanamento: o `-shm` no formato do SQLite, dividido com um `sqlite3` de verdade em outro processo.

O PostgreSQL também trabalha com snapshots, mas no nível padrão, `READ COMMITTED`, ele tira um novo a cada comando: dois `SELECT` iguais na mesma transação podem responder diferente. Um snapshot por transação é o `REPEATABLE READ`. Ele guarda versões velhas de linhas na própria tabela em vez de versões velhas de páginas num log, e deixa vários escritores trabalharem ao mesmo tempo, conferindo conflitos linha a linha. O curso de SQL mostra isso nos capítulos 18 e 19.
