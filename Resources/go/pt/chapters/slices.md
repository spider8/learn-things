## Arrays têm tamanho fixo

Um array é uma sequência de valores do mesmo tipo com um tamanho que faz parte do tipo: `[3]int` e `[4]int` são tipos diferentes. O tamanho é decidido na compilação e nunca muda.

```go
var grades [3]int
grades[0] = 7
grades[2] = 10
fmt.Println(grades, len(grades))

colors := [3]string{"vermelho", "verde", "azul"}
fmt.Println(colors[1])
```

Um índice constante fora do array nem compila:

```go,compile_fail,erro:out of bounds
days := [7]string{}
fmt.Println(days[7])
```

Arrays são valores: atribuir um array a outra variável, ou passá-lo para uma função, copia todos os elementos. Na prática, quase ninguém usa arrays diretamente. Eles existem como a memória por baixo das **slices**, que são o que você vai usar o tempo todo.

## Slices

Uma slice é uma janela sobre um array: o tipo `[]int`, sem número entre os colchetes, tem um tamanho que muda durante a execução. Um literal de slice parece um de array sem o tamanho:

```go
fruits := []string{"maçã", "uva", "pera"}
fmt.Println(fruits, len(fruits))
fruits[1] = "kiwi"
fmt.Println(fruits)
```

Por dentro, uma slice é uma struct pequena com três campos: um ponteiro para o array, o comprimento (`len`, quantos elementos ela mostra) e a capacidade (`cap`, quantos cabem no array a partir do começo da janela).

```memoria
main
  fruits: -> a  len 3, cap 3
heap
  a: [maçã kiwi pera]
```

Um índice fora do comprimento, calculado durante a execução, é um pânico:

```go,should_panic
fruits := []string{"maçã", "uva", "pera"}
i := len(fruits)
fmt.Println(fruits[i])
```

## Fatiar

A expressão `s[i:j]` cria uma slice nova que mostra os elementos de `i` até `j`, sem incluir `j`. Qualquer um dos dois pode faltar: `s[:2]` é do começo até 2, `s[1:]` é de 1 até o fim.

```go
grades := []int{7, 9, 4, 10}
fmt.Println(grades[1:3], grades[:2], grades[2:])
```

Fatiar **não copia** nada. A slice nova aponta para o mesmo array, e uma mudança feita por ela aparece na original:

```go
grades := []int{7, 9, 4, 10}
middle := grades[1:3]
middle[0] = 0
fmt.Println(grades, middle, len(middle), cap(middle))
```

```memoria
main
  grades: -> a  len 4, cap 4
  middle: -> a[1]  len 2, cap 3
heap
  a: [7 0 4 10]
```

A capacidade de `middle` é 3, e não 2: ela vai do começo da janela até o fim do array por baixo. Por isso `middle[:3]` é válido, e volta a mostrar o 10.

```figure slice-window
Arraste as bordas da fatia. `len` é a janela; `cap` vai até o fim do array.
```

## make e o valor zero

Para criar uma slice de um tamanho conhecido, use `make`, com o comprimento e, se quiser, a capacidade:

```go
score := make([]int, 3)
buffer := make([]byte, 0, 64)
fmt.Println(score, len(score), cap(score))
fmt.Println(len(buffer), cap(buffer))
```

O valor zero de uma slice é `nil`: sem array por baixo, com comprimento e capacidade zero. Uma slice `nil` funciona com `len`, `range` e `append`, e por isso quase nunca é preciso criá-la vazia de propósito:

```go
var names []string
fmt.Println(names == nil, len(names))
for _, n := range names {
	fmt.Println("nunca roda", n)
}
names = append(names, "Ana")
fmt.Println(names)
```

Um literal vazio, `[]int{}`, também tem comprimento 0 e se comporta igual, mas não é `nil`: compará-lo com `nil` dá `false`. Por isso, para saber se uma slice está vazia, pergunte `len(s) == 0`, que vale para as duas.

## append

O `append` acrescenta elementos no fim e devolve a slice resultante. Sempre guarde o resultado, normalmente na mesma variável:

```go
stack := []int{1, 2}
stack = append(stack, 3)
stack = append(stack, 4, 5)
more := []int{6, 7}
stack = append(stack, more...)
fmt.Println(stack)
```

O que o `append` faz depende da capacidade. Se ainda cabe, ele escreve no mesmo array e devolve uma slice mais comprida sobre ele. Se não cabe, aloca um array maior, copia tudo para lá e devolve uma slice sobre o array novo. O array velho fica para o coletor de lixo, se mais ninguém aponta para ele.

```figure slice-append
Aperte o botão até faltar espaço: o cabeçalho passa a apontar para um array novo.
```

```go
x := []int{1, 2, 3}
y := append(x, 4)
y[0] = 100
fmt.Println(x, y, cap(x), cap(y))
```

Aqui `x` tinha capacidade 3, o `append` precisou de um array novo, e mudar `y[0]` não afeta `x`.

Trocar de array custa uma cópia inteira, e por isso o array novo vem com folga. Até 256 elementos a capacidade dobra; daí em diante o passo encolhe aos poucos, até perto de 1,25 vez, e o resultado é arredondado para um dos tamanhos de bloco que o alocador tem. Num laço que começa de uma slice `nil`, as capacidades são 4, 8, 16, 32, 64, 128, 256, 512, 848 e 1280 (1, 2 e 4 no começo, se a slice sai da função). Mil `append` usam dez arrays e copiam 1.868 elementos, menos de dois por elemento: por isso ele é barato em média, e caro numa chamada azarada.

```figure append-growth
A capacidade cresce em degraus, e o total copiado fica em poucas cópias por elemento.
```

Esses números são do Go 1.27 e mudam entre versões; conte com os degraus, e não com os valores. Quando você já sabe quantos elementos vêm, `make([]int, 0, 1000)` reserva tudo de uma vez: nenhuma troca, nenhuma cópia, e o mesmo laço leva metade do tempo.

Agora o caso perigoso: quando sobra capacidade, duas slices criadas com `append` a partir da mesma base escrevem no **mesmo lugar**:

```go
base := make([]int, 3, 5)
a := append(base, 4)
b := append(base, 9)
fmt.Println(a, b)
```

```figure shared-append
Dois `append` na mesma base: quando sobra lugar, o segundo escreve por cima do primeiro.
```

O segundo `append` escreveu 9 na mesma posição em que o primeiro tinha escrito 4. A regra que evita isso: depois de `append`, use só a slice que ele devolveu, e não a original.

Com um pedaço de outra slice, nem isso basta. O pedaço tem capacidade sobrando, e o `append` escreve por cima do que vem depois dele. Um terceiro número ao fatiar, `s[i:j:k]`, limita a capacidade a `k-i`, e o `append` é obrigado a copiar:

```go
grades := []int{7, 9, 4, 10}
two := append(grades[:2], 0)
fmt.Println(grades, two)

grades = []int{7, 9, 4, 10}
two = append(grades[:2:2], 0)
fmt.Println(grades, two)
```

No primeiro caso, o 4 de `grades` virou 0. No segundo, `grades` ficou intacta.

## Percorrer com range

O `for range` sobre uma slice entrega o índice e uma **cópia** do elemento:

```go
prices := []float64{4.5, 12, 0.75}
total := 0.0
for i, p := range prices {
	fmt.Printf("%d: %.2f\n", i, p)
	total += p
}
fmt.Printf("total: %.2f\n", total)
```

Como o elemento é uma cópia, alterá-lo não muda a slice. Para alterar, use o índice:

```go
prices := []float64{10, 20}
for _, p := range prices {
	p *= 2
	_ = p
}
fmt.Println(prices)
for i := range prices {
	prices[i] *= 2
}
fmt.Println(prices)
```

A expressão depois do `range` é calculada uma vez só, antes da primeira volta. Com uma slice, o que se guarda é o cabeçalho: o número de voltas é o comprimento do começo, mesmo que o corpo faça `append`, e os elementos mudados no caminho aparecem. Com um array, o que se guarda é uma cópia dele inteiro, e as mudanças não aparecem:

```go
array := [3]int{1, 2, 3}
for _, n := range array {
	array[2] = 10
	fmt.Print(n, " ")
}
slice := []int{1, 2, 3}
for _, n := range slice {
	slice[2] = 10
	fmt.Print(n, " ")
}
```

O array dá `1 2 3`, e a slice, `1 2 10`.

## Funções com número variável de argumentos

Um último parâmetro com `...` antes do tipo aceita qualquer quantidade de argumentos, que chegam como uma slice. É assim que o `fmt.Println` funciona:

```go
func Sum(numbers ...int) int {
	total := 0
	for _, n := range numbers {
		total += n
	}
	return total
}

fmt.Println(Sum(), Sum(1, 2), Sum(4, 5, 6))
values := []int{10, 20, 30}
fmt.Println(Sum(values...))
```

Para passar uma slice que você já tem, ponha `...` depois dela.

## Slices passadas para funções

Uma slice passada para uma função é copiada, mas a cópia é só a struct de três campos: o array por baixo é o mesmo. Por isso a função consegue mudar os elementos, mas um `append` lá dentro não aparece para quem chamou, porque muda o comprimento da cópia:

```go
func Clear(s []int) {
	for i := range s {
		s[i] = 0
	}
}

func Grow(s []int) {
	s = append(s, 99)
	_ = s
}

v := []int{1, 2, 3}
Clear(v)
Grow(v)
fmt.Println(v)
```

Quando a função precisa aumentar a slice, ela devolve a slice nova, como o próprio `append` faz.

## Copiar de verdade e o pacote slices

O `copy(dst, src)` copia elementos de uma slice para outra e devolve quantos copiou (o menor dos dois comprimentos). Para uma cópia independente, crie o destino do tamanho certo:

```go
original := []int{3, 1, 2}
duplicate := make([]int, len(original))
copy(duplicate, original)
duplicate[0] = 100
fmt.Println(original, duplicate)
```

O pacote `slices` da biblioteca padrão tem as operações do dia a dia, prontas e testadas:

```go
v := []int{5, 2, 8, 2}
fmt.Println(slices.Contains(v, 8), slices.Index(v, 2))
sorted := slices.Clone(v)
slices.Sort(sorted)
fmt.Println(v, sorted, slices.Max(v))
```

O `slices.Clone` também resolve um problema de memória. Um pedaço pequeno aponta para o array inteiro, e enquanto o pedaço existir o array inteiro fica na memória. Uma função que lê um arquivo de 50 MB e devolve `data[:3]` prende os 50 MB por causa de três bytes; se devolver `slices.Clone(data[:3])`, o coletor libera o resto. Textos funcionam do mesmo jeito, e para eles existe `strings.Clone`.

Para tirar elementos do meio, `slices.Delete(s, i, j)` puxa os que vêm depois para a esquerda e devolve a slice mais curta. Ela trabalha no próprio array, e zera os lugares que sobram no fim:

```go
letters := []string{"a", "b", "c", "d", "e"}
shorter := slices.Delete(letters, 1, 2)
fmt.Printf("%q\n%q\n", shorter, letters)
```

Em código mais antigo aparece `append(letters[:1], letters[2:]...)`, que faz a mesma mudança sem zerar a sobra: o `"e"` ficaria repetido no fim do array. Nos dois jeitos, quem ainda usa `letters` vê a lista mexida. Se a original tem de ficar intacta, clone antes.

## Slices de slices

O tipo dos elementos pode ser outra slice, o que dá uma grade com linhas de tamanhos independentes:

```go
grid := make([][]string, 3)
for i := range grid {
	grid[i] = make([]string, 3)
	for j := range grid[i] {
		grid[i][j] = "."
	}
}
grid[1][1] = "X"
for _, row := range grid {
	fmt.Println(strings.Join(row, " "))
}
```

Cada linha é uma slice própria, com seu array. Por isso cada uma precisa do seu `make`: criar só a slice de fora deixa as linhas `nil`.
