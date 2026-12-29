## Um laço só

Go tem uma única palavra para laços: `for`. Não existe `while` nem `do ... while`; as formas que outras linguagens separam são variações do mesmo `for`. A mais conhecida tem três partes, separadas por ponto e vírgula: o que roda antes da primeira volta, a condição testada antes de cada volta, e o que roda no fim de cada volta.

```go
for i := 1; i <= 3; i++ {
	fmt.Println("volta", i)
}
```

Como no `if`, não há parênteses em volta das três partes, e as chaves são obrigatórias. A variável criada na primeira parte só existe dentro do laço.

O `i++` merece um comentário. Em Go, `++` e `--` são **comandos**, e não expressões: eles mudam a variável e não devolvem nada. Por isso não existe `++i`, e um `i++` não pode aparecer no meio de uma conta ou de uma atribuição:

```go,compile_fail,erro:syntax error
i := 0
proximo := i++
fmt.Println(proximo)
```

Parece uma restrição pequena, e é proposital: em C, expressões como `a[i++] = i` têm resultado difícil de prever, e Go simplesmente não deixa escrevê-las.

## Só com a condição

Qualquer das três partes pode ficar de fora. Sem a primeira e a última, sobra só a condição, e o `for` faz o papel do `while` de outras linguagens: repete enquanto a condição for verdadeira.

```go
n := 1000
divisoes := 0
for n > 1 {
	n /= 2
	divisoes++
}
fmt.Println(divisoes, "divisões por 2 até chegar em", n)
```

Esse formato é o natural quando você não sabe de antemão quantas voltas vão ser, só quando parar. A condição continua tendo de ser um `bool`, como a do `if`: `for n` não compila.

## Sem condição

Sem nenhuma das três partes, o `for` repete para sempre. A saída fica por conta de um `break`, que encerra o laço, ou de um `return`, que encerra a função inteira:

```go
func PrimeiroDivisor(n int) int {
	d := 2
	for {
		if n%d == 0 {
			return d
		}
		d++
	}
}

fmt.Println(PrimeiroDivisor(91), PrimeiroDivisor(97))
```

Repare que a função não precisa de um `return` depois do laço: o compilador sabe que um `for` sem condição e sem `break` nunca termina, e que portanto o fim do corpo é inalcançável.

Um laço sem fim por engano, com uma condição que nunca fica falsa, trava o programa. Neste app, um programa que passa de 5 segundos é interrompido, e um teste que passa de 3 segundos conta como falha. Quando isso acontecer, confira se a variável da condição muda a cada volta, e na direção certa.

## continue e break

Dentro de um laço, o `continue` pula o resto da volta atual e vai para a próxima, e o `break` sai do laço de vez:

```go
for i := 1; i <= 10; i++ {
	if i%3 == 0 {
		continue // múltiplos de 3 ficam de fora
	}
	if i > 8 {
		break // daqui em diante, nada interessa
	}
	fmt.Print(i, " ")
}
fmt.Println()
```

No `for` de três partes, o `continue` ainda roda a última parte: o `i++` acontece, e o laço não fica preso no mesmo número.

```figure for-anatomy
O caminho de cada volta, e para onde o `continue` e o `break` pulam.
```

O `continue` funciona bem como o "sair cedo" do capítulo de condicionais, só que para uma volta: os casos que não interessam são descartados no topo, e o trabalho de verdade fica no fim do corpo, sem recuo.

## Laços dentro de laços

Um laço pode ter outro dentro. O de dentro dá todas as suas voltas a cada volta do de fora:

```go
for linha := 1; linha <= 3; linha++ {
	for coluna := 1; coluna <= 4; coluna++ {
		fmt.Printf("%4d", linha*coluna)
	}
	fmt.Println()
}
```

Um `break` ou um `continue` sempre se refere ao laço mais interno em que está. Para sair dos dois laços de uma vez, dê um **rótulo** ao de fora, um nome seguido de dois-pontos, e use esse nome no `break`:

```go
busca:
for a := 1; a <= 9; a++ {
	for b := a; b <= 9; b++ {
		if a*b == 24 && a+b == 10 {
			fmt.Println("achei:", a, b)
			break busca
		}
	}
}
```

Sem o rótulo, o `break` sairia só do laço de dentro, e a busca continuaria com o próximo `a`. Rótulos são raros em Go e não precisam aparecer fora desse tipo de caso. Quando a vontade é sair de vários níveis, muitas vezes o mais claro é pôr os laços numa função própria e usar `return`.

Há um caso em que o rótulo é quase obrigatório: um `break` dentro de um `switch`, mesmo que o `switch` esteja dentro de um `for`, sai só do `switch`. Para sair do laço a partir de um `case`, é preciso o rótulo, ou um `return`.

## Contar com range

Para repetir algo um número fixo de vezes, o Go 1.22 trouxe uma forma mais curta: `for i := range n` dá `n` voltas, com `i` indo de `0` a `n-1`.

```go
for i := range 4 {
	fmt.Print(i, " ")
}
fmt.Println()
for range 3 {
	fmt.Print("oi ")
}
fmt.Println()
```

Quando o número da volta não interessa, a variável pode ficar de fora, como no segundo laço. O `i` tem o tipo do número que vem depois do `range`: com `range 4`, é um `int`.

O `range` também percorre slices, mapas e canais, que vêm em capítulos próprios, e até funções escritas para isso, assunto do capítulo de iteradores. O mais comum, por enquanto, é o texto.

## Percorrer um texto

O capítulo de formatação mostrou que uma `string` é uma sequência de bytes, e que uma letra acentuada ocupa mais de um. Um `for` de três partes com `s[i]` anda de byte em byte, e quebra as letras acentuadas ao meio. O `for range` sobre uma `string` anda de **runa** em **runa**: a cada volta, ele devolve a posição em bytes em que a runa começa e a runa em si.

```go
for i, r := range "pé de café" {
	fmt.Printf("%d:%c ", i, r)
}
fmt.Println()
```

O `é` de "pé" começa na posição `1` e ocupa também a `2`, e por isso a posição seguinte é a `3`. A runa sempre vem inteira.

```figure range-over-string
O mesmo texto percorrido de byte em byte e de runa em runa.
```

Quando só a runa interessa, troque a posição por `_`. Uma variável declarada no `for` e nunca usada é erro, como qualquer outra:

```go
frase := "pão de queijo"
letras := 0
for _, r := range frase {
	if r != ' ' {
		letras++
	}
}
fmt.Println(letras, "letras em", len(frase), "bytes")
```

E `for i := range s`, com uma variável só, dá apenas as posições. Se o texto tiver bytes que não formam UTF-8 válido, o `range` entrega a runa especial `U+FFFD`, o losango com interrogação, no lugar de cada byte estragado, e segue em frente.

## Uma variável nova a cada volta

Desde o Go 1.22, a variável de um `for` é **nova a cada volta**: cada volta tem a sua cópia de `i`, que começa com o valor que a anterior deixou. Antes, havia uma variável só para o laço inteiro, e qualquer closure criada dentro do laço enxergava essa mesma variável, que no fim valia o último número.

```go
var primeira func() int
for i := 0; i < 3; i++ {
	if i == 0 {
		primeira = func() int { return i }
	}
}
fmt.Println(primeira())
```

Hoje o programa imprime `0`: a closure guardou o `i` da primeira volta, que nunca mudou. Até o Go 1.21, ele imprimia `3`, o valor da variável única depois da última volta. Era um dos erros mais comuns da linguagem, principalmente com goroutines criadas dentro de laços, e a mudança veio para eliminá-lo.

```figure loop-variable
Duas funções e o `i` que cada uma guardou, na regra nova e na antiga.
```

A regra vale de acordo com a versão declarada no `go.mod` do módulo, e não com a versão do compilador instalado. Os módulos dos exercícios deste app declaram `go 1.25`, e todo projeto novo começa com uma versão recente. Mas, ao ler código antigo, lembre que ele pode ter sido escrito com a outra regra em mente, com linhas como `i := i` dentro do laço, que hoje não fazem diferença.
