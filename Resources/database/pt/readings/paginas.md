## Por que blocos

Um disco não lê um byte. Um SSD lê alguns kilobytes de cada vez, e o sistema operacional guarda arquivos na memória em blocos da mesma ordem de tamanho. Pedir um byte custa mais ou menos o mesmo que pedir o bloco inteiro em volta dele. Um banco que sabe disso organiza o arquivo em **páginas** de tamanho fixo e sempre lê e escreve páginas inteiras: uma leitura traz dezenas de linhas, e uma mudança reescreve a página que a contém, não o arquivo.

No banco de bolso toda página tem 4.096 bytes, e a página `n` começa no byte `(n - 1) × 4096`. As páginas são numeradas a partir de 1. Não existe página 0, e por isso o número 0 pode querer dizer "nenhuma" nos lugares que apontam para outras páginas.

## A página 1

Os primeiros 100 bytes do arquivo não são uma página de dados, e sim o cabeçalho do arquivo. Ele começa com o texto `SQLite format 3` e um byte zero, e o resto são números em posições fixas, todos em big-endian, o byte que vale mais primeiro:

```figure file-header
Os 100 bytes do cabeçalho de um arquivo real de 9 páginas, em hexadecimal. Clique num campo para ver os bytes dele: o tamanho da página é `10 00`, 16 × 256 = 4096.
```

Depois do cabeçalho, a página 1 é uma página comum: a raiz da `sqlite_schema`, a tabela que lista todas as outras tabelas e índices, com a página onde cada um começa.

## Dentro de uma página

Uma página da árvore tem quatro áreas, e duas delas crescem uma em direção à outra:

```figure page-inside
Uma folha do byte 0 ao byte 4095, fora de escala: o cabeçalho, os ponteiros, que crescem a partir do começo, o espaço livre e as células, que crescem a partir do fim. Cada ponteiro guarda a posição da célula dele.
```

O **cabeçalho** tem 8 bytes numa folha e 12 numa página interna. O primeiro byte é o tipo da página: 13 para folha de tabela, 5 para página interna de tabela, 10 e 2 para as folhas e páginas internas de um índice. Depois vêm o número de células e a posição onde as células começam e, nas páginas internas, o número da página do filho mais à direita. Outros dois campos cuidam dos buracos que as células apagadas deixam: a posição do primeiro bloco livre (bytes 1 e 2) e quantos bytes livres sobraram em pedaços pequenos demais para um bloco (byte 7). As peças deste curso deixam os dois em 0.

As **células** são as linhas, escritas do fim da página para trás, cada uma onde havia lugar. Os **ponteiros** são posições de 2 bytes até elas, um por célula, mantidos na ordem da chave. Inserir uma linha no meio de uma página move alguns ponteiros de 2 bytes e nunca as próprias linhas. E, como os ponteiros estão em ordem, o SQLite acha uma linha na página com uma busca binária neles; as peças do curso olham um por um, que é mais simples e dá a mesma resposta.

O que fica entre o último ponteiro e a primeira célula é **espaço livre**. Quando uma linha não cabe ali, a página está cheia e precisa se dividir, e isso é a parte 2.

## Uma linha em bytes

Uma linha numa folha de tabela é uma célula com três partes: o tamanho do registro, o rowid e o registro. O registro começa com o próprio cabeçalho: uma varint com o tamanho do cabeçalho, depois uma varint por coluna, o **tipo serial** da coluna:

```figure serial-types
Cada tipo serial e um exemplo dele numa linha, `(NULL, 300, 2.5, 1, 'Caio')`. Clique num tipo para ver o byte dele no cabeçalho e os bytes do valor.
```

Os valores vêm depois do cabeçalho, um atrás do outro, sem nada entre eles. Nada no registro diz qual coluna é qual: a ordem diz. Por isso um erro numa única varint faz todas as colunas seguintes saírem erradas.

## As simplificações do banco de bolso

O SQLite deixa buracos quando remove uma linha e joga linhas grandes em páginas de overflow. O banco de bolso compacta a página depois de toda remoção, então não há buracos, e recusa uma linha que não cabe numa página. As duas coisas são permitidas pelo formato: o SQLite lê esses arquivos sem reclamar.
