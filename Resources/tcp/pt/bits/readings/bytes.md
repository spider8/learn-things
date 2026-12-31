
## Oito respostas em fila

Um cabo leva bits, e a menor coisa que um programa lê dele é um **byte**: oito bits, 256 combinações. O byte não diz o que significa. O mesmo `01000101` é o número 69, a letra `E`, e o primeiro byte de quase todo pacote IPv4, onde as duas metades são dois números separados. Quem lê decide, e um protocolo é um acordo sobre isso.

O bit da esquerda vale 128 e cada um depois dele vale a metade. Ligue alguns e veja as três formas de escrever o resultado:

```figure byte-bits
Um byte, bit a bit. Clique num bit para virá-lo e veja o número, os dois dígitos hexadecimais e o que um cabeçalho IPv4 leria ali.
```

O hexadecimal existe por causa das metades. Quatro bits têm 16 combinações, e um dígito de `0` a `f` dá nome a cada uma. Então um byte é sempre dois dígitos, e cada dígito pode ser lido sem o outro. Em decimal, 69 esconde o 4 e o 5. Em hexadecimal, `45` os mostra.

É por isso que as ferramentas de rede imprimem pacotes em hexadecimal. Com alguma prática você lê `45` como "versão 4, cabeçalho de 5 palavras", sem fazer conta nenhuma.

## Mexer num bit sem mexer nos outros

Um cabeçalho TCP guarda oito flags num byte. Para ligar o SYN sem atrapalhar o ACK, é preciso uma operação que mude um bit e deixe os outros sete. Ela usa um segundo byte, a **máscara**, com 1 nos bits que interessam.

- `byte | máscara` liga os bits da máscara.
- `byte & ~máscara` os desliga.
- `byte ^ máscara` os vira.
- `byte & máscara` os olha: todos os outros viram 0.

Nas três primeiras, os bits em que a máscara é 0 saem como entraram.

```figure bit-operation
Um byte de flags do TCP, uma máscara e uma operação. Mude qualquer um deles e veja que bits do resultado mexeram.
```

Somar parece fazer o mesmo que `|`, e faz enquanto o bit está desligado. Com o bit já ligado, a soma vai um e estraga o vizinho: SYN é 2, e 2 + 2 é 4, que é RST. O `|` pode ser repetido quantas vezes você quiser.

Para olhar uma máscara com mais de um bit, decida qual é a pergunta. `(byte & máscara) !== 0` pergunta se **algum** está ligado. `(byte & máscara) === máscara` pergunta se **todos** estão. Com um bit só as duas são iguais, e é assim que o erro entra.

## Campos que não são bytes

Os cabeçalhos foram desenhados quando cada bit na linha custava dinheiro, e nada obriga um campo a ter 8. A versão do IPv4 tem 4 bits, o tamanho do cabeçalho tem os outros 4, e "não partir" é um único bit no meio de dois bytes.

Para as metades bastam um deslocamento e uma máscara: `byte >>> 4` traz a metade alta para baixo, e `byte & 0x0f` a apaga. Para campos de qualquer tamanho, numere os bits da lista inteira da esquerda para a direita, como nos desenhos das RFCs. O bit `i` está no byte `i >>> 3`, e dentro dele há `7 - i % 8` bits à direita.

É preciso cuidado com o JavaScript: as operações de bits dele trabalham com números de 32 bits **com sinal**. `1 << 31` é negativo. Para montar um número de 32 bits, multiplique por 2 em vez de deslocar, ou termine com `>>> 0`.

