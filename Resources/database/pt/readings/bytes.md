## Um byte, e como ele se escreve

Um arquivo é uma fila de **bytes**, e um byte é um número de 0 a 255. Não há mais nada lá dentro: os textos, os números grandes e as páginas do banco são combinações de bytes, e as peças deste curso mexem neles um a um.

Um byte tem 8 **bits**, cada um ligado (1) ou desligado (0). Cada bit vale o dobro do vizinho da direita:

```figure byte-bits
Os oito bits de um byte, do 7 ao 0, com o que cada um vale: 128, 64, 32, 16, 8, 4, 2 e 1. Em `1010 1100`, os ligados somam 172.
```

O byte `1010 1100` tem ligados os bits 7, 5, 3 e 2: 128 + 32 + 8 + 4 = 172. O bit 7, o da esquerda, é o **bit alto**. Com os oito ligados a soma dá 255, e é por isso que um byte não passa disso.

Escrever oito zeros e uns cansa, então quem lê arquivos usa **hexadecimal**, a base 16: os dígitos vão de 0 a 9 e depois de `a` (10) a `f` (15). Um dígito hexadecimal vale exatamente 4 bits, então um byte são sempre dois dígitos: `1010` é `a`, `1100` é `c`, e 172 é `ac`. O primeiro dígito vale 16 vezes o segundo: `ac` é 10 × 16 + 12 = 172, e `2c` é 2 × 16 + 12 = 44.

Em JavaScript, um número com `0x` na frente está em hexadecimal e um com `0b` está em binário: `0xac`, `0b10101100` e `172` são o mesmo número. Neste curso os bytes de um arquivo aparecem como pares de dígitos hexadecimais sem o `0x`, como `82 2c`, do jeito que um editor hexadecimal mostra. Para ver um número nessas bases, `(172).toString(16)` dá `'ac'` e `(172).toString(2)` dá `'10101100'`.

## Mexer em bits

Três operadores resolvem quase tudo o que o curso pede.

`a & b` fica só com os bits ligados nos dois números. Serve para **isolar** um pedaço: `127` é `0111 1111`, então `x & 127` apaga o bit alto e guarda os 7 de baixo, e `x & 128` só é diferente de zero quando o bit alto está ligado. Um número usado assim se chama **máscara**.

`a | b` liga os bits que estão ligados em qualquer um dos dois. Serve para **ligar** um bit: `x | 128` é `x` com o bit alto ligado.

`a << n` desloca os bits `n` casas para a esquerda, e `a >>> n` para a direita. Cada casa para a esquerda dobra o número, e cada casa para a direita o divide por 2 e joga fora o resto: `5 << 7` é 5 × 128 = 640, e `300 >>> 7` é 2, o mesmo que `Math.floor(300 / 128)`.

```figure bit-masks
Uma máscara por vez sobre o byte que você monta: o que ela apaga, o que ela guarda e o que ela liga.
```

Há uma armadilha, e ela vale para todos eles: **em JavaScript esses operadores trabalham com 32 bits**. O número é cortado para 32 bits antes da conta, e o resultado de `&`, `|` e `<<` é lido com sinal, de -2.147.483.648 a 2.147.483.647.

```ts
2 ** 31 | 0        // -2147483648: o bit 31 é o sinal
1 << 32            // 1: o deslocamento deu a volta
(2 ** 40 + 5) | 0  // 5: sumiram os bits acima do 31
2 ** 40 >>> 8      // 0: o certo seria 2 ** 32
```

O banco tem números de até 2^53 - 1, o maior inteiro que um `number` guarda sem erro (`Number.MAX_SAFE_INTEGER`). Para eles, troque os operadores por contas, que funcionam com qualquer tamanho:

```figure bit-arithmetic
Cada conta e o operador que ela substitui: `x % 128` no lugar de `x & 127`, `Math.floor(x / 128)` no de `x >>> 7` e `x * 128 + grupo` no de `(x << 7) | grupo`. Com x = 300 os dois concordam; com 2 ** 40 + 5, só o primeiro operador acerta.
```

Na primeira conta o operador também acerta com um número grande, porque `127` só olha os 7 bits de baixo, e o corte não mexe neles. Nas outras duas ele erra.

Com 256 no lugar de 128, as mesmas três contas tiram e põem um byte inteiro.

## Um número em vários bytes

Um byte vai até 255. Um número maior ocupa vários, e cada byte vale 256 vezes o seguinte, do mesmo jeito que cada dígito decimal vale 10 vezes o seguinte. 4.096 é 16 × 256 + 0, os bytes `10 00`. 70.000 em 4 bytes é `00 01 11 70`, porque 1 × 65.536 + 17 × 256 + 112 = 70.000.

Falta decidir a ordem em que os bytes vão para o arquivo. Com o byte que vale mais primeiro, como se escreve um número no papel, a ordem se chama **big-endian**. Com o que vale menos primeiro, **little-endian**. No arquivo do banco, o SQLite grava tudo em big-endian. Só o log e o índice dele, na parte 4 e no fim do curso, têm números na outra ordem. A memória de um Mac é little-endian, e por isso um número não pode ser copiado da memória para o arquivo do jeito que está.

```figure byte-order
4.096 e 70.000 nas duas ordens, com o peso de cada byte embaixo dele: em big-endian, `10 00` e `00 01 11 70`; em little-endian, `00 10` e `70 11 01 00`. A cor mais forte é a do byte que vale mais.
```

Ler dois bytes em big-endian é `data[at] * 256 + data[at + 1]`. Escrever é o caminho de volta: `Math.floor(valor / 256)` no primeiro byte e `valor % 256` no segundo. O curso traz essas contas prontas para 2 e 4 bytes (`getU16`, `putU16`, `getU32`, `putU32`); as da varint e dos inteiros do registro são suas.

## Números negativos

Bytes não têm sinal de menos. O formato guarda inteiros negativos em **complemento de dois**: num campo de `n` bytes, um número negativo `x` é guardado como `x + 256 ** n`. Em 1 byte, -1 vira 255 e -128 vira 128. Em 2 bytes, -300 vira 65.536 - 300 = 65.236.

```figure twos-complement
Em 1 byte, de `00` a `7f` são os números de 0 a 127, e de `80` a `ff` os de -128 a -1. Embaixo, 127 vira `7f`, -1 vira `ff`, -128 vira `80` e -300, em 2 bytes, vira `fe d4`.
```

Na leitura, o primeiro byte diz o sinal: se ele for 128 ou mais (o bit alto ligado), o número é negativo, e o valor é o que os bytes dizem menos `256 ** n`. `fe d4` é 65.236, o primeiro byte passa de 128, e 65.236 - 65.536 = -300. É por isso que 1 byte com sinal vai de -128 a 127, e não de 0 a 255: metade dos 256 valores fica com os negativos.

## Texto em bytes

Um texto também vira bytes, e a regra do arquivo é o **UTF-8**. Cada caractere tem um número no Unicode, o **code point**: `a` é 97, `é` é 233, `日` é 26.085 e `😀` é 128.512. O UTF-8 escreve esse número em 1 byte quando ele vai até 127, em 2 até 2.047, em 3 até 65.535 e em 4 daí em diante.

O primeiro byte diz quantos são. Ele começa por `0` quando está sozinho, por `110` quando são dois, por `1110` quando são três e por `11110` quando são quatro. Os seguintes começam sempre por `10`. Os bits que sobram depois desses começos são os do code point.

```figure text-bytes
Do code point aos bytes: os bits de cada caractere, repartidos entre 1 e 4 bytes.
```

Duas consequências aparecem nas peças. O tamanho de um texto no registro é o número de bytes, e não o `length` do JavaScript: `'é'.length` é 1 e o `é` ocupa 2 bytes, `'😀'.length` é 2 e ele ocupa 4. E ordenar textos pelos bytes dá a mesma ordem que ordenar pelos code points, porque um número maior nunca começa por um byte menor. Por dentro, o JavaScript guarda textos em UTF-16, em que isso não vale para caracteres como `😀`, e por isso o `<` dele não serve para comparar as chaves de um índice.

## Bytes em JavaScript

Um `Uint8Array` é um vetor de bytes: cada posição guarda um inteiro de 0 a 255, e escrever um valor maior guarda só os 8 bits de baixo (300 vira 44). Todas as páginas e registros do curso são `Uint8Array`.

```ts
const data = new Uint8Array(8);  // 8 bytes, todos 0
data[0] = 0x82;
data.set([1, 2, 3], 4);          // copia para as posições 4, 5 e 6
data.fill(0, 4);                 // zera da posição 4 até o fim
data.copyWithin(2, 0, 2);        // copia os bytes 0 e 1 para 2 e 3
```

Dois métodos tiram um pedaço, e a diferença entre eles importa em quase toda peça. `data.subarray(2, 6)` devolve uma **vista**: outro `Uint8Array` que enxerga os mesmos bytes, sem copiar, então escrever na vista muda `data`. `data.slice(2, 6)` devolve uma **cópia**, que não muda mais junto com `data`. Uma página devolve as células dela como vistas; antes de reescrever a página, guarde cópias.

Para o único número do curso que não é inteiro, um `DataView` lê e escreve um `float64` (o `number` do JavaScript, em 8 bytes) direto nos bytes, em big-endian quando você não pede outra coisa. Ele se constrói sobre o `buffer` que está por baixo do `Uint8Array`, e aí mora uma armadilha: uma vista pode começar no meio do buffer, então é preciso dizer onde.

```ts
const page = new Uint8Array(4096);
const part = page.subarray(100, 108);
part.byteOffset;                 // 100: onde a vista começa no buffer

const view = new DataView(part.buffer, part.byteOffset, part.byteLength);
view.setFloat64(0, 2.5);         // part: 40 04 00 00 00 00 00 00
view.getFloat64(0);              // 2.5
```

Com `new DataView(part.buffer)`, sem os outros dois argumentos, a conta começaria no byte 0 da página inteira, e o número iria parar 100 bytes antes do lugar.
