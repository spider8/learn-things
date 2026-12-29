## Por que blocos

Ler um byte da memória leva uns 100 nanossegundos. Ler um byte de um SSD leva dezenas de microssegundos, centenas de vezes mais. Num disco que gira são uns 10 milissegundos, o tempo de levar a cabeça até a trilha e esperar o prato trazer o dado. Quase todo esse tempo é de chegar, e não de transferir: trazer um byte ou os 4.096 em volta dele custa quase o mesmo.

Um banco aproveita isso dividindo o arquivo em **páginas** de tamanho fixo e sempre lendo e gravando páginas inteiras. É uma aposta na **localidade**: quem lê a linha 7 costuma querer a 8 logo depois, e 40 linhas de 100 bytes vêm numa leitura só. Quando a aposta falha e só uma linha interessava, as outras 39 vieram quase de graça.

Daqui sai a régua do curso inteiro. No tempo de uma leitura do disco cabem milhares de comparações na memória, então o custo de uma operação de banco se mede em **páginas lidas e gravadas**, e não em linhas nem em comparações.

## Por que 4.096 bytes

É o bloco do próprio disco: num Mac, `diskutil info /` diz `Device Block Size: 4096 Bytes`, e pedir menos que isso não economiza nada. É também o tamanho que o SQLite usa por padrão desde a versão 3.12.0, de 2016; antes era 1.024. O formato aceita as potências de 2 de 512 a 65.536, e o custo muda nos dois sentidos:

```figure page-size-tradeoff
Um milhão de linhas em cinco tamanhos de página, medido no sqlite3: páginas menores fazem mais viagens, maiores gravam mais por mudança.
```

Numa página pequena cabem poucas chaves, a árvore da parte 2 fica mais alta, e cada busca faz mais viagens ao disco. Uma página grande encarece toda mudança, porque trocar 1 byte de uma linha grava a página inteira. Gravar muito mais do que mudou se chama **amplificação de escrita**. De 4 KB para 64 KB a busca economiza uma viagem, e cada mudança passa a gravar 16 vezes mais.

No banco de bolso toda página tem 4.096 bytes, e a página `n` começa no byte `(n - 1) × 4096`. As páginas são numeradas a partir de 1. Não existe página 0, e por isso o número 0 pode querer dizer "nenhuma" nos lugares que apontam para outras páginas.

## A página 1

Os primeiros 100 bytes do arquivo não são uma página de dados, e sim o cabeçalho do arquivo. Ele começa com o texto `SQLite format 3` e um byte zero, e o resto são números em posições fixas, todos em big-endian, o byte que vale mais primeiro:

```figure file-header
Os 100 bytes do cabeçalho de um arquivo real de 9 páginas, em hexadecimal. Clique num campo para ver os bytes dele: o tamanho da página é `10 00`, 16 × 256 = 4096.
```

Depois do cabeçalho, a página 1 é uma página comum: a raiz da `sqlite_schema`, a tabela que lista todas as outras tabelas e índices, com a página onde cada um começa.

## Dentro de uma página

Uma página precisa guardar linhas de tamanhos diferentes, achá-las em ordem de chave e aceitar uma linha nova no meio. As duas saídas óbvias são caras. Com as linhas coladas uma na outra em ordem, inserir no começo de uma folha cheia empurra quase 4.000 bytes. Com vagas de tamanho fixo nada se move, mas um nome de 3 letras ocupa o mesmo lugar que um de 200.

O formato usa a **página com ponteiros**, em inglês *slotted page*, que é a de quase todo banco. Cada linha fica onde houver lugar, e uma lista de posições de 2 bytes guarda a ordem. Inserir no começo de uma folha com 39 linhas move 78 bytes de ponteiros e nenhuma linha.

```figure slotted-page-life
A mesma folha ao inserir e remover: o SQLite guarda o buraco e o reaproveita, o banco de bolso junta as células.
```

O **cabeçalho** tem 8 bytes numa folha e 12 numa página interna. O primeiro byte é o tipo da página: 13 para folha de tabela, 5 para página interna de tabela, 10 e 2 para as folhas e páginas internas de um índice. Depois vêm o número de células e a posição onde as células começam e, nas páginas internas, o número da página do filho mais à direita. Outros dois campos cuidam dos buracos que as células apagadas deixam: a posição do primeiro bloco livre (bytes 1 e 2) e quantos bytes livres sobraram em pedaços pequenos demais para um bloco (byte 7). As peças deste curso deixam os dois em 0.

As **células** são as linhas, escritas do fim da página para trás. Os **ponteiros** são as posições delas, um por célula, na ordem da chave. O que fica entre o último ponteiro e a primeira célula é **espaço livre**, e as duas áreas crescem uma em direção à outra. Quando uma linha não cabe ali, a página está cheia e precisa se dividir, e isso é a parte 2.

Três coisas valem em toda página, antes e depois de cada mudança: os ponteiros estão em ordem de chave, a lista deles nunca passa do começo das células, e nenhuma célula cruza outra. A primeira deixa o SQLite achar uma linha na página com uma busca binária nos ponteiros; as peças do curso olham um por um, que é mais simples e dá a mesma resposta.

O resto do banco conhece uma linha pela chave, nunca pela posição dos bytes dela. Por isso uma página pode mudar as células de lugar sem avisar ninguém.

## Um inteiro do tamanho que precisa

Uma linha está cheia de inteiros pequenos: o tamanho dela, o rowid, o tipo de cada coluna. Com 8 bytes para cada um, cinco deles por linha somariam 40 MB numa tabela de um milhão de linhas, quase tudo zeros. O formato os escreve como **varint**, um inteiro de tamanho variável: cada byte leva 7 bits do valor, e o bit alto diz se vem mais um. Até 127 é 1 byte, até 16.383 são 2, e os 40 MB viram uns 5.

O 300 ocupa dois bytes, `82 2c`. Em binário ele é `10 0101100`: os 7 bits de baixo vão no segundo byte, e os 2 de cima no primeiro, com o bit alto ligado. O preço é não saber onde o campo seguinte começa sem ler este. Com campos fixos, o quinto está sempre no mesmo lugar; com varints, é preciso passar pelos quatro anteriores.

## Uma linha em bytes

Toda tabela comum do SQLite tem uma chave inteira de 64 bits com sinal, o **rowid**. Não há dois iguais na mesma tabela, e é na ordem dele que as linhas ficam. Se o `INSERT` não diz qual é, o SQLite usa o maior da tabela mais 1. Uma coluna `INTEGER PRIMARY KEY` é só outro nome para o rowid, e por isso o registro guarda NULL no lugar dela. O curso usa rowids de 0 a 2^53 - 1, que ocupam de 1 a 8 bytes em varint, e não tem as tabelas `WITHOUT ROWID`, que usam outra chave.

Uma linha numa folha de tabela é uma célula com três partes: o tamanho do registro, o rowid e o **registro**, que são os valores. O SQLite chama de *payload* o conteúdo de uma célula, e numa tabela ou num índice ele é o registro. O registro começa com o próprio cabeçalho: uma varint com o tamanho do cabeçalho, depois uma varint por coluna, o **tipo serial** da coluna:

```figure serial-types
Cada tipo serial e um exemplo dele numa linha, `(NULL, 300, 2.5, 1, 'Caio')`. Clique num tipo para ver o byte dele no cabeçalho e os bytes do valor.
```

O tipo serial junta o tipo e o tamanho num número só. Um inteiro escolhe o menor tamanho em que cabe, e o 0 e o 1 nem ocupam lugar entre os valores. De 12 em diante, par é blob e ímpar é texto: um texto de `n` bytes tem o tipo `2n + 13`. Até 57 bytes esse número vai até 127 e gasta 1 byte do cabeçalho; com 58, já gasta 2.

```figure record-builder
Um registro que você monta: cada valor escolhe o seu tipo, e achar uma coluna é somar os tamanhos das anteriores.
```

Os valores vêm depois do cabeçalho, um atrás do outro, sem nada entre eles. Nada no registro diz qual coluna é qual: a ordem diz. Por isso um erro numa única varint faz todas as colunas seguintes saírem erradas. E, para achar a coluna 20, é preciso ler os 19 tipos anteriores e somar os tamanhos, então vale pôr as colunas pequenas e muito lidas no começo da tabela e os textos grandes no fim.

## As simplificações do banco de bolso

O SQLite deixa um buraco quando remove uma linha e o reaproveita se uma linha nova couber nele. O banco de bolso junta as células depois de toda remoção. É mais simples e não deixa buracos, mas para tirar uma linha pode mover quase a página inteira. O SQLite só faz isso quando a linha nova não cabe em nenhum buraco e caberia na soma deles.

A outra simplificação é que o banco de bolso recusa uma linha que não cabe numa página, enquanto o SQLite guarda o que sobra dela em **páginas de overflow**. As duas são permitidas pelo formato: o SQLite lê esses arquivos sem reclamar.
