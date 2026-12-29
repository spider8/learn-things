## Declarar com var

A forma completa de criar uma variável é com `var`, o nome e o tipo. O tipo vem **depois** do nome, ao contrário de C e Java:

```go
var idade int = 32
var nome string = "Rita"
var ativo bool = true
fmt.Println(nome, idade, ativo)
```

Quando há um valor inicial, o tipo pode ficar de fora, e o compilador deduz pelo valor. As duas linhas abaixo criam variáveis do mesmo tipo, `float64`:

```go
var preco float64 = 9.90
var desconto = 1.50 // float64, deduzido do valor
fmt.Println(preco - desconto)
```

Vários nomes podem ser declarados juntos, num bloco entre parênteses. É comum no topo de um arquivo, para variáveis do pacote:

```go
var (
	cidade = "Recife"
	ano    = 2026
)
fmt.Println(cidade, ano)
```

## A forma curta

Dentro de uma função, quase sempre se usa a forma curta, `:=`, que declara e atribui de uma vez, deduzindo o tipo:

```go
nome := "Rita"
idade := 32
altura := 1.68
fmt.Println(nome, idade, altura)
```

Repare na diferença entre `:=` e `=`. O primeiro **cria** uma variável; o segundo **muda** o valor de uma que já existe. Usar `:=` com um nome que já existe, sem nenhum nome novo do lado esquerdo, é erro:

```go,compile_fail,erro:no new variables on left side of :=
contador := 1
contador := 2
fmt.Println(contador)
```

E a forma curta só existe dentro de funções. Fora delas, no nível do pacote, cada linha tem de começar com uma palavra-chave (`var`, `const`, `func`, `type`, `import`):

```go,compile_fail,erro:non-declaration statement outside function body
package main

import "fmt"

limite := 10

func main() {
	fmt.Println(limite)
}
```

Várias variáveis podem ser criadas na mesma linha, e a atribuição múltipla permite trocar dois valores sem variável auxiliar, porque o lado direito é calculado inteiro antes de qualquer atribuição:

```go
a, b := 1, 2
a, b = b, a
fmt.Println(a, b)
```

Um nome com mais de uma palavra junta as palavras com maiúsculas no meio: `precoUnitario`, e não `preco_unitario`. E o tamanho do nome acompanha o tamanho do trecho em que ele vale. Um `n` basta numa função de três linhas; uma variável usada a função inteira merece uma palavra que diga o que ela guarda.

## Valor zero

Em Go, não existe variável sem valor. Uma variável declarada sem valor inicial recebe o **valor zero** do seu tipo: `0` para números, `false` para `bool`, `""` (texto vazio) para `string`, e `nil` para ponteiros, slices, mapas e outros tipos que você vai conhecer depois.

```go
var quantidade int
var media float64
var pronto bool
var apelido string
fmt.Println(quantidade, media, pronto)
fmt.Printf("apelido: %q\n", apelido)
```

Isso elimina uma classe inteira de erros de C, onde uma variável não inicializada guarda o lixo que estava na memória. E deixa o código mais curto: um contador começa em zero sem você escrever `= 0`.

## Os tipos básicos

Os tipos que você vai usar quase sempre:

| Tipo | Para quê | Valor zero |
|---|---|---|
| `int` | inteiros em geral | `0` |
| `float64` | números com casas decimais | `0` |
| `string` | texto | `""` |
| `bool` | verdadeiro ou falso | `false` |

Existem variações com tamanho fixo, para quando o tamanho importa: guardar milhões de valores, falar com um protocolo de rede, ler um formato de arquivo.

| Família | Tipos |
|---|---|
| inteiros com sinal | `int8`, `int16`, `int32`, `int64`, `int` |
| inteiros sem sinal | `uint8`, `uint16`, `uint32`, `uint64`, `uint` |
| ponto flutuante | `float32`, `float64` |
| apelidos | `byte` é `uint8`; `rune` é `int32` |

O número é a quantidade de bits. Um `int8` vai de -128 a 127, um `uint8` de 0 a 255. O `int` sem número tem o tamanho natural da máquina: 64 bits em qualquer Mac ou PC atual.

A regra prática é simples: use `int`, `float64`, `string` e `bool`, a menos que tenha um bom motivo para outro tipo. Um "bom motivo" é algo concreto, como um formato de arquivo que define um campo de 16 bits, ou um vetor com milhões de valores em que metade da memória faz diferença.

O `float64` é quase exato, e o quase importa. Ele guarda 53 bits de precisão, uns 15 a 17 dígitos, e escreve o número em binário. Lá, 0,1 não tem fim, como 1/3 não tem em decimal, e o que fica guardado é o vizinho mais próximo que cabe. A soma de dois vizinhos pode não ser o vizinho da soma:

```go
a, b := 0.1, 0.2
fmt.Println(a + b)
fmt.Println(a+b == 0.3)
```

Por isso, não compare dois `float64` com `==`: veja se a diferença entre eles é menor que um valor pequeno, escolhido por você. E não guarde dinheiro em `float64`. Guarde os centavos, num `int`, e ponha a vírgula só na hora de mostrar.

## Tipagem estática

Cada variável tem um tipo fixo, decidido na compilação. Uma variável `int` nunca guarda texto:

```go,compile_fail,erro:cannot use "três"
var vagas int = 3
vagas = "três"
fmt.Println(vagas)
```

E o Go não converte tipos por conta própria, nem entre números. Somar um `int` com um `float64` é erro, mesmo que a conta pareça óbvia:

```go,compile_fail,erro:mismatched types int and float64
itens := 3
precoUnitario := 2.50
fmt.Println(itens * precoUnitario)
```

A conversão é sempre explícita, escrita como se o tipo fosse uma função: `float64(itens)`. Converter de ponto flutuante para inteiro **corta** a parte decimal, sem arredondar:

```go
itens := 3
precoUnitario := 2.50
total := float64(itens) * precoUnitario
fmt.Println(total)
media := 7.9
fmt.Println(int(media))
```

Converter para um tipo menor também corta, e corta bits: fica a ponta de baixo do número, a que cabe. O 300 precisa de nove bits, e um `uint8` guarda oito:

```go
n := 300
fmt.Println(uint8(n))
```

O resultado é 44, que é 300 sem os 256 do nono bit. O Go não avisa, nem ao compilar nem ao rodar, e conferir se o valor cabe é com você. Já um `float64` grande demais para o inteiro de destino dá um resultado que depende da máquina.

Dividir dois inteiros também dá um inteiro, com a parte decimal cortada, e o `%` dá o resto da divisão. Para ter as casas decimais, converta **antes** de dividir:

```go
litros, garrafas := 7, 2
fmt.Println(litros/garrafas, litros%garrafas)
fmt.Println(float64(litros) / float64(garrafas))
fmt.Println(-7/2, -7%2)
```

```figure where-to-convert
A mesma conta com a conversão depois e antes de dividir.
```

O corte é sempre na direção do zero, e o resto leva o sinal do número dividido: `-7/2` é `-3`, e `-7%2` é `-1`. Por isso, para saber se um número é ímpar, compare com `n%2 != 0`, e não com `n%2 == 1`.

Parece burocrático, mas cada conversão escrita é um ponto onde você decidiu o que acontece com as casas decimais ou com um valor que não cabe. Em linguagens que convertem sozinhas, essa decisão fica escondida e aparece como um bug estranho meses depois.

## Constantes

Uma constante é um valor fixo, conhecido na compilação, declarado com `const`. Não usa `:=` e não pode mudar:

```go,compile_fail,erro:cannot assign to limite
const limite = 3
limite = 4
fmt.Println(limite)
```

O valor de uma constante tem de ser calculável pelo compilador: números, textos, `true`/`false` e contas com eles:

```go
const segundosPorDia = 60 * 60 * 24
const saudacao = "Olá, " + "Go"
fmt.Println(segundosPorDia, saudacao)
```

O resultado de uma chamada de função comum, que só existe quando o programa roda, não serve: `const agora = time.Now()` não compila.

Uma constante sem tipo declarado tem uma propriedade curiosa: ela é só um número, e ganha tipo quando é usada. Por isso a mesma constante pode entrar numa conta com `int` e noutra com `float64`, sem conversão:

```go
const dobro = 2
inteiro := 21 * dobro
decimal := 1.25 * dobro
fmt.Println(inteiro, decimal)
```

Quando nada em volta pede um tipo, vale o **tipo padrão** do valor. Um número inteiro vira `int`, um número com ponto vira `float64`, uma letra entre aspas simples vira `rune`, um texto vira `string`, e `true` vira `bool`. É por isso que `n := 3` cria um `int`.

As contas entre constantes sem tipo são feitas pelo compilador com o valor exato, sem passar pelo arredondamento do `float64`. A comparação que falhou com variáveis dá certo aqui:

```go
fmt.Println(0.1+0.2 == 0.3)
fmt.Println(7/2*2.0, 7/2.0*2)
```

A segunda linha tem uma armadilha. O `7/2` é uma divisão entre dois inteiros, mesmo sem variável nenhuma, e dá 3 antes de o `2.0` entrar na conta: o total é 6. Um ponto num dos lados da própria divisão basta para ela guardar as casas decimais, e aí o total é 7.

O compilador também confere se o valor cabe no tipo de destino. Um número grande demais para um `uint8`, por exemplo, nem compila:

```go,compile_fail,erro:overflows
var nivel uint8 = 300
fmt.Println(nivel)
```

O mesmo valor calculado durante a execução não é conferido: ele simplesmente dá a volta.

```go
var nivel uint8 = 250
nivel += 10
fmt.Println(nivel)
```

250 mais 10 daria 260, que não cabe nos 8 bits de um `uint8`, e o que sobra é 4.

```figure integer-wrap
Some até passar do limite: o bit que não cabe se perde, e o número dá a volta.
```

Num tipo com sinal, como o `int8`, os mesmos oito bits são lidos de outro jeito: o primeiro vale -128, e não 128. A soma que passa de 127 acende esse bit, e o número cai para o lado dos negativos.

Nada disso é erro para o Go: o programa segue com o número trocado. O compilador só pega o que ele consegue ver: com as duas constantes na mesma conta, `uint8(250) + 10`, ele faria a soma sozinho e recusaria o programa.
