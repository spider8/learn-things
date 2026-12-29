## O que uma gravação quer dizer

Quando um programa chama `write`, os bytes não vão para o disco. Eles vão para o cache do sistema operacional, uma cópia na memória que o sistema grava depois, quando quiser, na ordem que quiser. Abaixo dele, o disco tem um cache próprio que faz o mesmo. Para o programa, a gravação voltou e parece feita. Para o disco, nada aconteceu ainda.

O único jeito de saber que os bytes estão mesmo no disco é pedir e esperar: `fsync` no Unix. Num Mac, o `fsync` só entrega os bytes ao disco, que ainda pode guardá-los no próprio cache. O `F_FULLFSYNC` espera o disco também, e o SQLite o usa quando o `PRAGMA fullfsync` está ligado. O `sqlite3` do macOS vem com ele desligado nos commits e ligado nos checkpoints (`checkpoint_fullfsync`).

```figure write-path
Três páginas descendo do programa ao disco: cada chamada leva até um andar, e o corte apaga o que ainda não chegou ao último.
```

As três chamadas custam coisas muito diferentes. Num Mac com SSD, gravar uma página de 4 KB levou 1 µs com o `write`, 31 µs com um `fsync` depois e 3,8 ms com um `F_FULLFSYNC`, quase quatro mil vezes entre parecer gravado e estar gravado. É essa espera que limita os commits de um banco. Com 3,8 ms por sync cabem uns 263 syncs num segundo, e é perto disso que o WAL chega na tabela da leitura anterior, com um sync por commit.

Neste curso, um sync volta quando tudo o que foi gravado naquele arquivo antes dele chegou a um lugar que sobrevive a uma queda de energia. Ele não diz nada sobre a ordem entre dois syncs: se um programa grava a página 7 e depois a página 3 e a energia acaba antes do sync, o disco pode ter a página 3 nova e a página 7 velha.

Cada peça da parte 4 conta os seus syncs, e a tela Queda de energia do laboratório é feita em cima dessa regra. Ela registra toda gravação e todo sync de uma rodada, corta a energia depois de qualquer um deles, e oferece três desfechos:

```figure power-cut-outcomes
As páginas 2, 7 e 3 gravadas, com um sync depois da 2, e o que o disco tem delas quando a energia acaba: todas novas, 7 e 3 velhas, ou a 3 metade nova e metade velha.
```

## Uma página cortada ao meio

Um disco grava em setores, de 512 ou 4096 bytes. Muitos discos gravam um setor inteiro ou não gravam nada, mas o SQLite não conta com isso. Ele supõe que um setor pode ficar pela metade, com a parte gravada contínua a partir de uma das pontas, e só confia num setor inteiro quando o sistema diz que garante. Uma página do banco pode ocupar vários setores, e a energia também pode acabar entre um e outro. O resultado é uma **página rasgada**: a primeira metade nova, a segunda velha, e nada dentro da página que diga isso.

As partes 1 e 2 gravam as páginas no lugar, e uma página rasgada ali é uma página de B-tree com células que apontam para além do que foi gravado. Nada consegue consertá-la, porque a versão velha já foi. É para esse caso que servem as somas do log: um quadro rasgado ao meio falha a soma, e a recuperação para antes dele.

## Nunca por cima da única cópia

Se uma gravação pode parar no meio, gravar por cima da única cópia boa de uma página é apostar que a energia não vai acabar. Os dois modos do SQLite seguem a mesma regra: antes de mexer na única cópia boa, garantir outra em lugar seguro, com um sync.

Eles escolhem cópias diferentes. O journal de rollback guarda à parte a versão **velha**, e depois de uma queda a recuperação **desfaz** a mudança (*undo*). O WAL guarda a versão **nova**, e a recuperação a **refaz** (*redo*). O ponto de commit de cada um sai daí. No journal, é o momento em que a cópia velha deixa de existir; no log, é o momento em que a nova está inteira no disco.

## O journal de rollback

Antes de mudar uma página do banco, o modo padrão do SQLite copia a página como estava para um arquivo `-journal`. Depois:

1. sync do journal: as versões velhas estão seguras;
2. gravar no cabeçalho do journal quantas páginas ele tem, e outro sync;
3. gravar as páginas novas no arquivo do banco;
4. sync do banco;
5. apagar o journal: esse é o commit.

O passo 2 existe porque o cabeçalho só pode dizer "há duas páginas aqui" quando elas já estão seguras. Se ele chegasse ao disco antes delas, a recuperação copiaria lixo para o banco. São três syncs por transação, e cada página é gravada duas vezes. Na tabela da leitura anterior, o journal faz por isso um terço dos commits do WAL.

Uma queda antes do passo 5 deixa um journal para trás, e o próximo programa que abrir o arquivo copia as páginas velhas de volta. Isso vale até entre os passos 4 e 5, com o banco novo já inteiro no disco: enquanto o journal existe, a transação não aconteceu.

Uma queda logo depois do passo 5 tem uma ressalva. Apagar um arquivo é uma mudança no diretório, e o `synchronous = FULL`, o padrão, não espera que ela chegue ao disco. O journal pode reaparecer e desfazer a última transação. O banco continua inteiro, mas um commit já respondido se perde. O nível `EXTRA` faz também o sync do diretório e fecha essa brecha.

## O log no lugar

O modo WAL guarda a versão **nova** em vez disso. Um commit acrescenta um quadro por página mudada no arquivo `-wal` e faz um sync só; o arquivo do banco não é tocado. Quem lê procura cada página no log primeiro.

Mais tarde, um checkpoint copia as versões mais novas de volta para o arquivo do banco, e ali a regra da cópia boa pede uma ordem: sync do log, copiar as páginas, sync do banco, e só então o log pode recomeçar. Copiar antes do sync do log poderia deixar no banco metade de uma transação que o log não tem inteira. Recomeçar o log antes do sync do banco apagaria a única cópia boa das páginas que ainda estavam a caminho.

```figure crash-points
A mesma transferência nos dois modos, com uma queda em cada passo: antes do commit volta tudo, depois dele fica tudo.
```

O commit é um sync, no fim do log. Esse é o SQLite com `PRAGMA synchronous = FULL`; com `NORMAL`, que o `sqlite3` que vem com o macOS usa no modo WAL, um commit não faz sync nenhum, e uma queda de energia pode levar os últimos commits, ainda assim cada um inteiro ou nada dele. O banco de bolso sempre faz o sync. Nos dois casos, uma queda só pode deixar um log que termina no meio de uma transação. A recuperação lê quadros até o último commit cujas somas batem todas e ignora o resto. Nada é gravado no lugar antes de estar seguro em outro lugar.

## O que a tela Queda de energia mostra

Os mesmos três roteiros rodam nos dois modos: três transferências entre contas em páginas diferentes, cinquenta inserções numa tabela com índice, e uma transferência e uma inserção seguidas de um checkpoint e de mais uma transferência. Depois de cada corte, o banco é aberto de novo com as peças em uso e julgado de três jeitos: as B-trees precisam estar bem formadas, o índice precisa ter exatamente tantas entradas quanto a tabela tem linhas, e as linhas precisam ser o estado depois da última transação confirmada ou o estado depois da que estava a caminho, nunca uma mistura.

Com o log desligado, alguns pontos de corte falham. Uma transferência que gravou a página do débito mas não a do crédito deixa dinheiro sumido; uma divisão que gravou o filho novo mas não o pai perde linhas; uma tabela e o seu índice discordam. Com o WAL, todo ponto de corte de todo roteiro passa, nos três desfechos, e esse é o último desafio do curso: passar com o seu próprio log, a sua recuperação e o seu checkpoint.

O disco do laboratório é um modelo, e não um disco de verdade. Discos de verdade já mentiram sobre syncs, e sistemas de arquivos de verdade reordenam metadados. Do que o SQLite supõe sobre o armazenamento, o modelo segue a parte principal: um sync diz a verdade, e o que passou por ele não se perde. No resto ele é mais simples que um disco. Do que ainda estava sem sync no corte, chega tudo, não chega nada, ou chega tudo com a última gravação pela metade. Um disco de verdade pode ficar com qualquer combinação.
