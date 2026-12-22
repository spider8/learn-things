## O que uma gravação quer dizer

Quando um programa chama `write`, os bytes não vão para o disco. Eles vão para o cache do sistema operacional, uma cópia na memória que o sistema grava depois, quando quiser, na ordem que quiser. Abaixo dele, o disco tem um cache próprio que faz o mesmo. Para o programa, a gravação voltou e parece feita. Para o disco, nada aconteceu ainda.

O único jeito de saber que os bytes estão mesmo no disco é pedir e esperar: `fsync` no Unix. Num Mac, o `fsync` só entrega os bytes ao disco, que ainda pode guardá-los no próprio cache; o `F_FULLFSYNC` espera o disco também, e o SQLite o usa quando o `PRAGMA fullfsync` está ligado. Neste curso, um sync volta quando tudo o que foi gravado naquele arquivo antes dele chegou a um lugar que sobrevive a uma queda de energia. Ele não diz nada sobre a ordem entre dois syncs: se um programa grava a página 7 e depois a página 3 e a energia acaba antes do sync, o disco pode ter a página 3 nova e a página 7 velha.

Cada peça da parte 4 conta os seus syncs, e a tela Queda de energia do laboratório é feita em cima dessa regra. Ela registra toda gravação e todo sync de uma rodada, corta a energia depois de qualquer um deles, e oferece três desfechos:

```figure power-cut-outcomes
As páginas 2, 7 e 3 gravadas, com um sync depois da 2, e o que o disco tem delas quando a energia acaba: todas novas, 7 e 3 velhas, ou a 3 metade nova e metade velha.
```

## Uma página cortada ao meio

Um disco grava em setores, de 512 ou 4096 bytes, e um setor normalmente é gravado inteiro ou não é gravado. Uma página do banco pode ocupar vários setores, e a energia pode acabar entre eles. O resultado é uma **página rasgada**: a primeira metade nova, a segunda velha, e nada dentro da página que diga isso.

As partes 1 e 2 gravam as páginas no lugar, e uma página rasgada ali é uma página de B-tree com células que apontam para além do que foi gravado. Nada consegue consertá-la, porque a versão velha já foi. É para esse caso que servem as somas do log: um quadro rasgado ao meio falha a soma, e a recuperação para antes dele.

## O journal de rollback

O modo padrão do SQLite protege uma transação guardando a versão **velha** de cada página. Antes de mudar uma página do banco, ele copia a página como estava para um arquivo `-journal`. Depois:

1. sync do journal: as versões velhas estão seguras;
2. gravar as páginas novas no arquivo do banco;
3. sync do banco;
4. apagar o journal: esse é o commit.

Uma queda antes do passo 4 deixa um journal para trás, e o próximo programa que abrir o arquivo copia as páginas velhas de volta. Uma queda depois dele deixa um banco novo e inteiro. O preço é pelo menos dois syncs por transação, e toda página gravada duas vezes.

## O log no lugar

O modo WAL guarda a versão **nova** em vez disso. Um commit acrescenta um quadro por página mudada no arquivo `-wal` e faz um sync só; o arquivo do banco não é tocado. Quem lê procura cada página no log primeiro. Mais tarde, um checkpoint copia as versões mais novas de volta para o arquivo do banco, faz o sync dele, e deixa o log recomeçar.

```figure commit-order
O rollback põe a cópia velha no journal, grava e sincroniza o banco, e confirma ao apagar o journal; o WAL confirma no sync do log, e o banco só muda mais tarde.
```

O commit é um sync, no fim do log. Esse é o SQLite com `PRAGMA synchronous = FULL`; com `NORMAL`, que o `sqlite3` que vem com o macOS usa no modo WAL, um commit não faz sync nenhum, e uma queda de energia pode levar os últimos commits, ainda assim cada um inteiro ou nada dele. O banco de bolso sempre faz o sync. Nos dois casos, uma queda só pode deixar um log que termina no meio de uma transação. A recuperação lê quadros até o último commit cujas somas batem todas e ignora o resto. Nada é gravado no lugar antes de estar seguro em outro lugar.

## O que a tela Queda de energia mostra

Os mesmos três roteiros rodam nos dois modos: três transferências entre contas em páginas diferentes, cinquenta inserções numa tabela com índice, e uma transferência e uma inserção seguidas de um checkpoint e de mais uma transferência. Depois de cada corte, o banco é aberto de novo com as peças em uso e julgado de três jeitos: as B-trees precisam estar bem formadas, o índice precisa ter exatamente tantas entradas quanto a tabela tem linhas, e as linhas precisam ser o estado depois da última transação confirmada ou o estado depois da que estava a caminho, nunca uma mistura.

Com o log desligado, alguns pontos de corte falham. Uma transferência que gravou a página do débito mas não a do crédito deixa dinheiro sumido; uma divisão que gravou o filho novo mas não o pai perde linhas; uma tabela e o seu índice discordam. Com o WAL, todo ponto de corte de todo roteiro passa, nos três desfechos, e esse é o último desafio do curso: passar com o seu próprio log, a sua recuperação e o seu checkpoint.

O disco do laboratório é um modelo, e não um disco de verdade. Discos de verdade já mentiram sobre syncs, e sistemas de arquivos de verdade reordenam metadados. A documentação do SQLite lista o que ele supõe sobre o armazenamento, e o modelo segue essas suposições: um sync diz a verdade, e só a última gravação antes do corte pode rasgar.
