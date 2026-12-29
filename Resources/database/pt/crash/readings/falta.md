## Quatro promessas, dezesseis peças

A primeira leitura listou quatro promessas que um banco faz: os dados moram num arquivo que qualquer programa consegue ler, achar uma linha não exige ler todas, uma mudança acontece inteira ou não acontece, e vários usuários podem dividir os dados com segurança. As partes 1 e 2 cumpriram as duas primeiras. A parte 3 acrescentou uma linguagem para fazer perguntas, e a parte 4 cumpriu as duas últimas: o log torna todo commit inteiro, e os snapshots deixam leitores e um escritor dividirem o arquivo.

O arquivo que você monta abre no `sqlite3`, com o log, e os planos batem com os que o SQLite imprime para as mesmas consultas. É um banco de verdade, em alguns milhares de linhas. Esta leitura conta o que ainda o separa do SQLite, e onde cada parte que falta entraria.

## Mais de um processo

As conexões do laboratório moram num programa só e dividem o objeto `Wal`. As conexões do SQLite costumam ser processos diferentes que não dividem nada além dos arquivos. Elas se coordenam pelo arquivo `-shm`, mapeado na memória de cada processo, que guarda o índice dos quadros e as marcas dos leitores, e por travas em bytes isolados dele. Um processo que morre segurando uma trava a solta, porque o sistema operacional larga as travas dele. A parte 5 escreve esse índice, e a tela Dois processos divide um arquivo com o `sqlite3`.

A mesma maquinaria dá ao SQLite um **tempo de espera para ocupado** (*busy timeout*): em vez de falhar na hora com `database is locked`, uma conexão pode esperar alguns milissegundos e tentar de novo. A maioria dos programas configura um. Ele resolve a espera por outro escritor, e não o snapshot velho, que a leitura anterior tratou com o `BEGIN IMMEDIATE`.

## O journal de rollback

O banco de bolso tem dois modos, sem log e WAL. O padrão do SQLite é um terceiro, o journal de rollback, que a leitura sobre o disco descreveu: páginas velhas copiadas para o lado, o banco gravado no lugar, o journal apagado para fazer o commit. Ele funciona em sistemas de arquivos que não conseguem dividir memória entre processos, como drives de rede, e mantém o banco num arquivo só entre uma transação e outra. O WAL é mais rápido para a maioria dos programas, e é por isso que o laboratório o usa.

## Linhas maiores que uma página

Aqui uma linha precisa caber numa página, e as peças recusam uma que não cabe. O SQLite guarda o começo de uma linha grande na célula e o resto em **páginas de overflow**, uma corrente em que cada página começa com o número da próxima, em 4 bytes, e a última traz 0. Sobram 4.092 bytes de dados em cada uma. É assim que um texto de um megabyte cabe num banco de páginas de 4 KB.

Numa tabela, um registro de até 4.061 bytes fica inteiro na célula, e é esse o limite que o curso adota (num índice, 1.002). Acima disso, o SQLite escolhe quanto deixar na célula para que as páginas da corrente saiam cheias: 489 + (P − 489) mod 4.092, para um registro de P bytes, e só 489 quando essa conta passa de 4.061. Um registro de 10.000 bytes deixa 1.816 na célula e 8.184 em duas páginas cheias.

```figure overflow-chain
Uma linha que cresce até sair da folha: o começo fica na célula, e o resto numa corrente de páginas.
```

O preço aparece na leitura. Buscar aquela linha de 10.000 bytes lê três páginas onde uma bastaria, e uma coluna declarada depois do texto grande só é alcançada passando pela corrente inteira. Uma coluna pequena declarada antes dele sai da célula sem tocar em nenhuma página de overflow.

## Manter o arquivo arrumado

Uma remoção libera espaço dentro das páginas, e não no arquivo. O banco de bolso só tira uma folha da árvore quando ela fica vazia. Com 20.000 linhas e 19 de cada 20 removidas, quase toda folha fica com uma linha, e nenhuma sai: 1.000 linhas continuam em 952 folhas, e toda varredura lê todas. O SQLite move células entre vizinhas quando uma página fica vazia demais, e a mesma remoção deixa a tabela com 31 páginas.

```figure vacuum-before-after
Um arquivo de 20.000 linhas, depois de remover 19 de cada 20 e depois do `VACUUM`: cada quadrado é uma página.
```

As outras 925 vão para a lista de livres, e o arquivo continua com 3,9 MB. Isso ajuda quem vai inserir de novo, porque as páginas livres são usadas primeiro. Quem quer o espaço de volta roda o `VACUUM`, que grava cada tabela e índice num arquivo temporário, em folhas cheias, e copia o resultado por cima do original. O preço é regravar tudo, com nenhuma outra conexão escrevendo e até o dobro do tamanho do arquivo livre no disco. O `auto_vacuum` devolve as páginas livres a cada commit, sem encher melhor as folhas.

## O resto do SQL

O SQL da parte 3 é um pedaço pequeno. O SQL de verdade acrescenta junções externas, subconsultas, `HAVING`, `DISTINCT`, funções de janela, restrições como `UNIQUE` e chaves estrangeiras, e centenas de funções. O planner de um motor de verdade estima custos com as estatísticas do `ANALYZE`, anda nos índices de trás para frente para o `DESC`, e usa índices de várias colunas.

Ele também escolhe a ordem das junções, e essa é a parte difícil: dez tabelas podem ser juntadas em 3,6 milhões de ordens, uma para cada permutação. Comparar todas levaria mais tempo do que muita consulta. O SQLite monta a ordem uma tabela por vez e guarda só os melhores caminhos parciais, 12 ou 18 numa consulta de três tabelas ou mais, e por isso pode perder a ordem ótima.

## Tipos

A parte 5 dá ao banco de bolso os tipos do SQLite: a afinidade a partir do tipo declarado, as conversões na entrada e antes de uma comparação, e o `STRICT` como opção de cada tabela. O que ele ainda deixa de fora está na leitura daquela parte: valores blob, a diferença entre 3 e 3.0, `typeof()` e `CAST`, e ordenações (collations) além da ordem dos bytes.

## Onde ler mais

O curso de SQL mostra as mesmas ideias do lado do PostgreSQL: o planner no capítulo 15, transações e isolamento no 18, MVCC no 19, travas no 20, e o armazenamento, com o WAL dele e a versão dele das páginas de overflow, o TOAST, no 22. A documentação do próprio SQLite é curta e exata: as páginas sobre o formato do arquivo, sobre o WAL e sobre o commit atômico descrevem, byte a byte, os arquivos que você acabou de montar.
