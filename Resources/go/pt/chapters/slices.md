## Arrays têm tamanho fixo

Um array é uma sequência de valores do mesmo tipo com um tamanho que faz parte do tipo: `[3]int` e `[4]int` são tipos diferentes. O tamanho é decidido na compilação e nunca muda.

```go
var notas [3]int
notas[0] = 7
notas[2] = 10
fmt.Println(notas, len(notas))

cores := [3]string{"vermelho", "verde", "azul"}
fmt.Println(cores[1])
```

Um índice constante fora do array nem compila:

```go,compile_fail,erro:out of bounds
dias := [7]string{}
fmt.Println(dias[7])
```

Arrays são valores: atribuir um array a outra variável, ou passá-lo para uma função, copia todos os elementos. Na prática, quase ninguém usa arrays diretamente. Eles existem como a memória por baixo das **slices**, que são o que você vai usar o tempo todo.

## Slices

Uma slice é uma janela sobre um array: o tipo `[]int`, sem número entre os colchetes, tem um tamanho que muda durante a execução. Um literal de slice parece um de array sem o tamanho:

```go
frutas := []string{"maçã", "uva", "pera"}
fmt.Println(frutas, len(frutas))
frutas[1] = "kiwi"
fmt.Println(frutas)
```

Por dentro, uma slice é uma struct pequena com três campos: um ponteiro para o array, o comprimento (`len`, quantos elementos ela mostra) e a capacidade (`cap`, quantos cabem no array a partir do começo da janela).

```memoria
main
  frutas: -> a  len 3, cap 3
heap
  a: [maçã kiwi pera]
```

Um índice fora do comprimento, calculado durante a execução, é um pânico:

```go,should_panic
frutas := []string{"maçã", "uva", "pera"}
i := len(frutas)
fmt.Println(frutas[i])
```

## Fatiar

A expressão `s[i:j]` cria uma slice nova que mostra os elementos de `i` até `j`, sem incluir `j`. Qualquer um dos dois pode faltar: `s[:2]` é do começo até 2, `s[1:]` é de 1 até o fim.

```go
notas := []int{7, 9, 4, 10}
fmt.Println(notas[1:3], notas[:2], notas[2:])
```

Fatiar **não copia** nada. A slice nova aponta para o mesmo array, e uma mudança feita por ela aparece na original:

```go
notas := []int{7, 9, 4, 10}
meio := notas[1:3]
meio[0] = 0
fmt.Println(notas, meio, len(meio), cap(meio))
```

```memoria
main
  notas: -> a  len 4, cap 4
  meio: -> a[1]  len 2, cap 3
heap
  a: [7 0 4 10]
```

A capacidade de `meio` é 3, e não 2: ela vai do começo da janela até o fim do array por baixo. Por isso `meio[:3]` é válido, e volta a mostrar o 10.

## make e o valor zero

Para criar uma slice de um tamanho conhecido, use `make`, com o comprimento e, se quiser, a capacidade:

```go
placar := make([]int, 3)
buffer := make([]byte, 0, 64)
fmt.Println(placar, len(placar), cap(placar))
fmt.Println(len(buffer), cap(buffer))
```

O valor zero de uma slice é `nil`: sem array por baixo, com comprimento e capacidade zero. Uma slice `nil` funciona com `len`, `range` e `append`, e por isso quase nunca é preciso criá-la vazia de propósito:

```go
var nomes []string
fmt.Println(nomes == nil, len(nomes))
for _, n := range nomes {
	fmt.Println("nunca roda", n)
}
nomes = append(nomes, "Ana")
fmt.Println(nomes)
```

## append

O `append` acrescenta elementos no fim e devolve a slice resultante. Sempre guarde o resultado, normalmente na mesma variável:

```go
pilha := []int{1, 2}
pilha = append(pilha, 3)
pilha = append(pilha, 4, 5)
outra := []int{6, 7}
pilha = append(pilha, outra...)
fmt.Println(pilha)
```

O que o `append` faz depende da capacidade. Se ainda cabe, ele escreve no mesmo array e devolve uma slice mais comprida sobre ele. Se não cabe, aloca um array maior (o dobro, enquanto a slice é pequena; as grandes crescem em passos menores), copia tudo para lá e devolve uma slice sobre o array novo. O array velho fica para o coletor de lixo.

```go
x := []int{1, 2, 3}
y := append(x, 4)
y[0] = 100
fmt.Println(x, y, cap(x), cap(y))
```

```memoria
--- depois de y := append(x, 4): não cabia, array novo
main
  x: -> a  len 3, cap 3
  y: -> b  len 4, cap 6
heap
  a: [1 2 3]
  b: [100 2 3 4 · ·]
```

Aqui `x` tinha capacidade 3, o `append` precisou de um array novo, e mudar `y[0]` não afeta `x`. Agora o caso perigoso: quando sobra capacidade, duas slices criadas com `append` a partir da mesma base escrevem no **mesmo lugar**:

```go
base := make([]int, 3, 5)
a := append(base, 4)
b := append(base, 9)
fmt.Println(a, b)
```

```memoria
--- depois dos dois append: cabia, o mesmo array
main
  base: -> a  len 3, cap 5
  a: -> a  len 4, cap 5
  b: -> a  len 4, cap 5
heap
  a: [0 0 0 9 ·]
```

O segundo `append` escreveu 9 na mesma posição em que o primeiro tinha escrito 4. A regra que evita isso: depois de `append`, use só a slice que ele devolveu, e não a original.

Com um pedaço de outra slice, nem isso basta. O pedaço tem capacidade sobrando, e o `append` escreve por cima do que vem depois dele. Um terceiro número ao fatiar, `s[i:j:k]`, limita a capacidade a `k-i`, e o `append` é obrigado a copiar:

```go
notas := []int{7, 9, 4, 10}
duas := append(notas[:2], 0)
fmt.Println(notas, duas)

notas = []int{7, 9, 4, 10}
duas = append(notas[:2:2], 0)
fmt.Println(notas, duas)
```

No primeiro caso, o 4 de `notas` virou 0. No segundo, `notas` ficou intacta.

## Percorrer com range

O `for range` sobre uma slice entrega o índice e uma **cópia** do elemento:

```go
precos := []float64{4.5, 12, 0.75}
total := 0.0
for i, p := range precos {
	fmt.Printf("%d: %.2f\n", i, p)
	total += p
}
fmt.Printf("total: %.2f\n", total)
```

Como o elemento é uma cópia, alterá-lo não muda a slice. Para alterar, use o índice:

```go
precos := []float64{10, 20}
for _, p := range precos {
	p *= 2
	_ = p
}
fmt.Println(precos)
for i := range precos {
	precos[i] *= 2
}
fmt.Println(precos)
```

## Funções com número variável de argumentos

Um último parâmetro com `...` antes do tipo aceita qualquer quantidade de argumentos, que chegam como uma slice. É assim que o `fmt.Println` funciona:

```go
func Soma(numeros ...int) int {
	total := 0
	for _, n := range numeros {
		total += n
	}
	return total
}

fmt.Println(Soma(), Soma(1, 2), Soma(4, 5, 6))
valores := []int{10, 20, 30}
fmt.Println(Soma(valores...))
```

Para passar uma slice que você já tem, ponha `...` depois dela.

## Slices passadas para funções

Uma slice passada para uma função é copiada, mas a cópia é só a struct de três campos: o array por baixo é o mesmo. Por isso a função consegue mudar os elementos, mas um `append` lá dentro não aparece para quem chamou, porque muda o comprimento da cópia:

```go
func Zerar(s []int) {
	for i := range s {
		s[i] = 0
	}
}

func Crescer(s []int) {
	s = append(s, 99)
	_ = s
}

v := []int{1, 2, 3}
Zerar(v)
Crescer(v)
fmt.Println(v)
```

Quando a função precisa aumentar a slice, ela devolve a slice nova, como o próprio `append` faz.

## Copiar de verdade e o pacote slices

O `copy(destino, origem)` copia elementos de uma slice para outra e devolve quantos copiou (o menor dos dois comprimentos). Para uma cópia independente, crie o destino do tamanho certo:

```go
original := []int{3, 1, 2}
copia := make([]int, len(original))
copy(copia, original)
copia[0] = 100
fmt.Println(original, copia)
```

O pacote `slices` da biblioteca padrão tem as operações do dia a dia, prontas e testadas:

```go
v := []int{5, 2, 8, 2}
fmt.Println(slices.Contains(v, 8), slices.Index(v, 2))
ordenada := slices.Clone(v)
slices.Sort(ordenada)
fmt.Println(v, ordenada, slices.Max(v))
```

## Slices de slices

O tipo dos elementos pode ser outra slice, o que dá uma grade com linhas de tamanhos independentes:

```go
grade := make([][]string, 3)
for i := range grade {
	grade[i] = make([]string, 3)
	for j := range grade[i] {
		grade[i][j] = "."
	}
}
grade[1][1] = "X"
for _, linha := range grade {
	fmt.Println(strings.Join(linha, " "))
}
```

Cada linha é uma slice própria, com seu array. Por isso cada uma precisa do seu `make`: criar só a slice de fora deixa as linhas `nil`.
