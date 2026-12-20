## Quatro promessas, dezesseis peças

A primeira leitura listou quatro promessas que um banco faz: os dados moram num arquivo que qualquer programa consegue ler, achar uma linha não exige ler todas, uma mudança acontece inteira ou não acontece, e vários usuários podem dividir os dados com segurança. As partes 1 e 2 cumpriram as duas primeiras. A parte 3 acrescentou uma linguagem para fazer perguntas, e a parte 4 cumpriu as duas últimas: o log torna todo commit inteiro, e os snapshots deixam leitores e um escritor dividirem o arquivo.

O arquivo que você monta abre no `sqlite3`, com o log, e os planos batem com os que o SQLite imprime para as mesmas consultas. É um banco de verdade, em alguns milhares de linhas. Esta leitura conta o que ainda o separa do SQLite, e onde cada parte que falta entraria.

## Mais de um processo

As conexões do laboratório moram num programa só e dividem o objeto `Wal`. As conexões do SQLite costumam ser processos diferentes que não dividem nada além dos arquivos. Elas se coordenam pelo arquivo `-shm`, mapeado na memória de cada processo, que guarda o índice dos quadros e as marcas dos leitores, e por travas em bytes isolados dele. Um processo que morre segurando uma trava a solta, porque o sistema operacional larga as travas dele. A parte 5 escreve esse índice, e a tela Dois processos divide um arquivo com o `sqlite3`.

A mesma maquinaria dá ao SQLite um **tempo de espera para ocupado** (*busy timeout*): em vez de falhar na hora com `database is locked`, uma conexão pode esperar alguns milissegundos e tentar de novo. A maioria dos programas configura um.

## O journal de rollback

O banco de bolso tem dois modos, sem log e WAL. O padrão do SQLite é um terceiro, o journal de rollback, que a leitura sobre o disco descreveu: páginas velhas copiadas para o lado, o banco gravado no lugar, o journal apagado para fazer o commit. Ele funciona em sistemas de arquivos que não conseguem dividir memória entre processos, como drives de rede, e mantém o banco num arquivo só entre uma transação e outra. O WAL é mais rápido para a maioria dos programas, e é por isso que o laboratório o usa.

## Linhas maiores que uma página

Aqui uma linha precisa caber numa página, e as peças recusam uma que não cabe. O SQLite guarda o começo de uma linha grande na célula e o resto em **páginas de overflow**, uma corrente em que cada página começa com o número da próxima. É assim que um texto de um megabyte cabe num banco de páginas de 4 KB. Os limites deste curso, uma célula de até 4.061 bytes numa tabela e 1.002 num índice, ficam logo abaixo do ponto em que o SQLite começaria a usar páginas de overflow.

## Manter o arquivo arrumado

Depois de muitas remoções, o banco de bolso fica cheio de folhas meio vazias e as páginas livres continuam no arquivo. O SQLite rebalanceia páginas que ficam vazias demais, movendo células entre vizinhas. O `VACUUM` reconstrói o arquivo inteiro, compactando cada tabela e índice e descartando as páginas livres, e o `auto_vacuum` pode devolver páginas ao sistema de arquivos conforme elas são liberadas.

## O resto do SQL

O SQL da parte 3 é um pedaço pequeno. O SQL de verdade acrescenta junções externas, subconsultas, `HAVING`, `DISTINCT`, funções de janela, restrições como `UNIQUE` e chaves estrangeiras, e centenas de funções. O planner de um motor de verdade estima custos com as estatísticas do `ANALYZE`, reordena junções, anda nos índices de trás para frente para o `DESC`, e usa índices de várias colunas. O SQLite então compila o plano num programa para a própria máquina virtual dele, que chama o mesmo tipo de cursor que você escreveu; o `EXPLAIN` sem `QUERY PLAN` mostra esse programa, uma instrução por linha.

## Tipos

O banco de bolso conhece três tipos e guarda toda tabela como `STRICT`, então o SQLite recusa os mesmos valores errados que ele. Tabelas comuns do SQLite são mais tolerantes: uma coluna tem uma **afinidade de tipo**, uma preferência, e o SQLite converte o valor quando consegue e guarda como veio quando não consegue. O texto `'42'` numa coluna `INTEGER` vira o número 42; o texto `'abc'` continua texto. Blobs, datas guardadas como texto ou número, e ordenações diferentes da ordem dos bytes também ficam de fora aqui.

## Onde ler mais

O curso de SQL mostra as mesmas ideias do lado do PostgreSQL: o planner no capítulo 15, transações e isolamento no 18, MVCC no 19, travas no 20, e o armazenamento, com o WAL dele e a versão dele das páginas de overflow, o TOAST, no 22. A documentação do próprio SQLite é curta e exata: as páginas sobre o formato do arquivo, sobre o WAL e sobre o commit atômico descrevem, byte a byte, os arquivos que você acabou de montar.
