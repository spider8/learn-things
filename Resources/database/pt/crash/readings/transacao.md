## Tudo ou nada

Passar 30 reais da conta de Ana para a de Bia são duas mudanças: tirar 30 de uma linha e pôr 30 na outra. Entre as duas há um momento em que o dinheiro não está em lugar nenhum. Se o programa cair ali, os 30 somem, e nada nas duas linhas diz que falta alguma coisa.

Uma **transação** é um grupo de comandos que o banco trata como uma mudança só: ou todos valem, ou nenhum vale. Ela começa no `BEGIN` e termina de dois jeitos. O `COMMIT` confirma o grupo, e daí em diante o banco promete não o perder. O `ROLLBACK` desiste dele e deixa tudo como estava antes do `BEGIN`. Uma queda no meio tem o efeito de um `ROLLBACK`. Um comando fora de um `BEGIN` é uma transação de um comando só, e por isso um `UPDATE` que muda mil linhas também não fica pela metade.

```figure transaction-states
Uma transferência passo a passo, com uma queda onde você quiser: sem transação o dinheiro some no meio, com ela só existem o antes e o depois.
```

O estado do meio existe sempre, porque o programa muda uma linha de cada vez. O que o banco promete é que ninguém o vê: nem outra conexão enquanto a transação corre, nem quem abrir o arquivo depois de uma queda.

## Quatro letras

As promessas de uma transação são conhecidas por uma sigla, **ACID**:

- **Atomicidade**: os comandos do grupo valem todos, ou nenhum vale.
- **Consistência**: quem parte de um estado que obedece às regras chega a outro que obedece.
- **Isolamento**: transações que correm ao mesmo tempo não se atrapalham. Existem vários níveis, e cada um diz o que ainda deixa passar.
- **Durabilidade**: uma transação confirmada sobrevive a uma queda.

Três letras são trabalho do banco, e a parte 4 monta as peças de cada uma. O log e a recuperação entregam a atomicidade e a durabilidade. Os snapshots e a regra de um escritor por vez entregam o isolamento.

A consistência é quase toda do seu programa. O banco confere as regras que você declarou, como um `NOT NULL`, mas não sabe que a soma das contas precisa continuar a mesma. Se o programa tirar 30 de Ana e puser 20 em Bia, o banco confirma o erro inteiro e não o perde mais.

## O que dá errado com dois ao mesmo tempo

Duas conexões somam ao mesmo saldo, que é 100. A lê 100 e calcula 110. B lê 100 e calcula 120. A grava 110, B grava 120, e a soma de A sumiu: o certo era 130. Isso se chama **atualização perdida**, e nenhum comando dá erro. O problema está na conta de B, feita sobre uma leitura que ficou velha.

Com cada conexão dentro de um `BEGIN`, o desfecho muda. No modo WAL, o SQLite vê que B leu antes do commit de A e recusa o `UPDATE` de B com `database is locked`. Repetir o comando dá o mesmo erro, porque a leitura de B continua velha. B precisa de um `ROLLBACK` e de começar de novo: aí lê 110 e grava 130.

```figure lost-update
Duas somas no mesmo saldo: sem transação uma some sem aviso; com `BEGIN` a segunda é recusada; com `BEGIN IMMEDIATE` ela é recusada antes de ler, e basta tentar de novo.
```

O `BEGIN IMMEDIATE` pega a vez de escrever logo no começo, antes de ler. A segunda conexão ouve no próprio `BEGIN` que o banco está ocupado, espera a primeira terminar e já lê o valor novo. É a forma certa para uma transação que lê um valor, faz uma conta no programa e grava o resultado. Quando a conta cabe no comando, como em `UPDATE account SET balance = balance + 10`, nem isso é preciso, porque ler e gravar já são uma transação só.

## Quanto custa uma transação

O `COMMIT` só pode responder depois que a mudança chegou a um lugar que sobrevive a uma queda, e esperar o disco é a parte cara. A tabela traz as linhas por segundo que o SQLite inseriu num Mac com SSD, esperando o disco de verdade em cada commit, nos dois modos que a próxima leitura explica:

| modo | uma linha por transação | mil linhas por transação |
|---|---|---|
| journal | 84 | 80.647 |
| WAL | 264 | 222.209 |

São números de uma rodada e valem como ordem de grandeza. Inserir uma linha dá quase o mesmo trabalho nas duas colunas. O que muda é o número de esperas: mil linhas numa transação esperam por um commit no lugar de mil. Por isso uma carga grande vai dentro de um `BEGIN`. Uma transação longa também tem preço: enquanto ela está aberta ninguém mais escreve, e uma queda perde o grupo inteiro.

## O ponto de commit

Uma transação muda várias páginas, e o disco grava uma de cada vez. Para o grupo passar a valer de uma vez só, o banco precisa de um único fato no disco que separe "não aconteceu" de "aconteceu". Antes dele, uma queda desfaz tudo; depois dele, não desfaz nada. Esse fato é o **ponto de commit**. O que vem antes é preparação, que pode ser jogada fora, e o que vem depois é arrumação, que pode ser refeita.

Escolher esse fato é a maior parte do trabalho desta parte do curso. A próxima leitura conta o que um disco garante de verdade, que é menos do que parece, e mostra os dois pontos de commit que o SQLite usa: apagar um arquivo, ou terminar um log.
