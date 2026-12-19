## Duas promessas cumpridas, duas pela frente

A primeira leitura listou quatro promessas. As oito peças cumprem duas: os dados moram num arquivo que qualquer programa que leia o formato entende, e achar uma linha não exige ler todas. As outras duas, uma mudança que acontece inteira ou não acontece e dois programas usando o banco ao mesmo tempo com segurança, precisam de uma maquinaria que este curso não constrói. Esta leitura conta que maquinaria é essa e o que mais separa o banco de bolso do SQLite.

## Transações e a luz que acaba

No fim de cada comando, o `flush()` do pager grava as páginas sujas uma por uma, direto no arquivo. Se a luz acabar no meio, algumas páginas estão novas e outras velhas. Um pai pode apontar para um filho que nunca foi gravado, ou uma página pode guardar metade de uma divisão. O arquivo fica malformado, e nada nele diz em quais páginas confiar.

O SQLite tem dois jeitos de tornar um commit atômico. No **journal de rollback**, o padrão, antes de mudar uma página do banco ele copia a página original para um arquivo separado, o `-journal`, e garante que essa cópia chegou ao disco. Só então grava o banco. O commit é o momento em que o journal é apagado. Se a máquina parar no meio, o próximo programa que abrir o arquivo encontra o journal, copia as páginas antigas de volta, e o banco fica como estava antes de a transação começar.

No modo **WAL** é o contrário. As páginas mudadas são acrescentadas num arquivo `-wal`, e a transação conta como confirmada quando o último quadro dela, marcado como commit, está gravado em segurança. Quem lê procura primeiro no WAL a versão mais nova de cada página. De tempos em tempos, um **checkpoint** copia as páginas de volta para o arquivo do banco. Uma transação cortada no meio não tem quadro de commit, então é ignorada.

Os dois dependem de o disco cumprir o que promete sobre a ordem: o SQLite chama `fsync` para esperar os bytes chegarem de fato ao disco antes do passo que depende deles.

## Mais de um programa

Um banco costuma ser compartilhado. No modo de rollback, o SQLite se coordena com travas no arquivo: muitos leitores podem ter uma trava compartilhada, um escritor pega uma trava reservada enquanto prepara as mudanças, e uma exclusiva enquanto grava o arquivo, quando ninguém pode ler. No modo WAL, leitores não bloqueiam o escritor e o escritor não bloqueia leitores, porque cada leitor vê o banco como estava no último commit que encontrou no WAL. Continua havendo um escritor só por vez.

O banco de bolso é um programa só, com um pager só na memória. Não há ninguém por quem esperar.

## Linhas maiores que uma página

Aqui uma linha precisa caber numa página, e as peças recusam a que não cabe. O SQLite guarda o começo de uma linha grande na célula e o resto em **páginas de overflow**, uma corrente em que cada página começa com o número da seguinte. É assim que um texto de um megabyte cabe num banco de páginas de 4 KB. Os limites deste curso, uma célula de até 4.061 bytes na tabela e 1.002 no índice, ficam logo abaixo do ponto em que o SQLite passaria a usar páginas de overflow.

## Manter o arquivo arrumado

Depois de muitas remoções, o banco de bolso fica cheio de folhas meio vazias, e as páginas livres continuam dentro do arquivo. O SQLite rebalanceia as páginas que ficam vazias demais, movendo células entre vizinhas. O `VACUUM` reconstrói o arquivo inteiro, juntando cada tabela e índice e jogando fora as páginas livres, e o `auto_vacuum` pode devolver páginas ao sistema de arquivos à medida que elas são liberadas.

## O lado da consulta

O console do laboratório aceita um SQL pequeno: uma tabela por vez, igualdade e intervalos na chave ou numa coluna com índice. Um motor de SQL de verdade transforma qualquer consulta numa árvore, e um **planner** escolhe como executá-la: qual índice, em que ordem juntar as tabelas, se ordena ou anda por um índice que já está em ordem. O SQLite compila o resultado num programa para a máquina virtual dele, que então chama o mesmo tipo de cursor que você escreveu. O planner baseia as escolhas em estimativas, e o `ANALYZE` guarda estatísticas de cada índice para melhorá-las.

## Tipos

O banco de bolso conhece três tipos e grava toda tabela como `STRICT`, então o SQLite recusa os mesmos valores errados que ele recusa. As tabelas comuns do SQLite são mais tolerantes: uma coluna tem uma **afinidade de tipo**, uma preferência, e o SQLite converte o valor quando consegue e guarda do jeito que veio quando não consegue. O texto `'42'` numa coluna `INTEGER` vira o número 42; o texto `'abc'` continua texto. Blobs, datas guardadas como texto ou número e collations diferentes da ordem dos bytes também ficam de fora aqui.

## Onde ler mais

O curso de SQL trata de várias dessas coisas pelo lado do PostgreSQL: transações e isolamento no capítulo 18, MVCC no 19, travas no 20, o planner no 15, e o armazenamento, com o WAL e a versão dele do overflow, o TOAST, no 22. As ideias são as mesmas; as escolhas são outras, e ver as duas é o que interessa.
