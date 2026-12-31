## A mesma função para vários tipos

Imagine uma função que diz se um valor está numa slice. Para `[]int` ela é um laço simples; para `[]string`, o mesmo laço com outro tipo; para `[]float64`, de novo. Antes dos genéricos, ou se copiava a função para cada tipo, ou se usava `any` e se perdia a checagem do compilador.

Com **parâmetros de tipo**, a função é escrita uma vez, com o tipo como parâmetro entre colchetes:

```go
func Contains[T comparable](list []T, target T) bool {
	for _, v := range list {
		if v == target {
			return true
		}
	}
	return false
}

fmt.Println(Contains([]int{3, 7, 9}, 7))
fmt.Println(Contains([]string{"go", "rust"}, "zig"))
```

`T` é o parâmetro de tipo, e `comparable` é a **restrição**: o que `T` precisa saber fazer. Aqui, ser comparável com `==`, porque o laço compara. Na chamada, o compilador deduz `T` pelos argumentos: `int` na primeira, `string` na segunda. E ele continua checando tudo: misturar tipos não compila.

```go,compile_fail,erro:cannot use "sete"
func Contains[T comparable](list []T, target T) bool {
	for _, v := range list {
		if v == target {
			return true
		}
	}
	return false
}

fmt.Println(Contains([]int{3, 7, 9}, "sete"))
```

## Restrições são interfaces

Uma restrição é uma interface. A mais aberta é `any`, que aceita qualquer tipo, mas por isso mesmo não garante operação nenhuma além de atribuir e passar adiante:

```go,compile_fail,erro:cannot use operator
func Max[T any](a, b T) T {
	if a > b {
		return a
	}
	return b
}

fmt.Println(Max(3, 8))
```

Nem todo tipo tem `>`: um mapa, por exemplo, não tem. Para comparar com `<` e `>`, a biblioteca padrão tem a restrição `cmp.Ordered`, que reúne os inteiros, os números de ponto flutuante e os textos:

```go
func Max[T cmp.Ordered](a, b T) T {
	if a > b {
		return a
	}
	return b
}

fmt.Println(Max(3, 8), Max(2.5, -1.0))
fmt.Println(Max("abacaxi", "banana"))
```

Essa função existe pronta na linguagem desde o Go 1.21: `max(3, 8)` e `min(3, 8)` aceitam os mesmos tipos, sem import.

O que une `any`, `comparable` e `cmp.Ordered` é uma ideia só: a restrição é um **conjunto de tipos**. Ela diz quais tipos podem ser `T`, e o corpo da função só pode fazer o que **todos** eles sabem fazer. Por isso apertar a restrição **aumenta** o que dá para escrever lá dentro. Com `any` entra tudo, e não sobra operação que sirva a todos:

```figure type-set
Escolha a restrição: quais tipos entram, e o que o corpo da função pode fazer com eles.
```

Um caso merece cuidado. O `comparable` aceita também `any` e outras interfaces, desde o Go 1.20, embora o valor guardado nelas possa não se comparar. O programa compila, e a falta aparece na execução:

```go,should_panic
func Contains[T comparable](list []T, target T) bool {
	for _, v := range list {
		if v == target {
			return true
		}
	}
	return false
}

fmt.Println(Contains([]any{1, "go"}, any("go")))
fmt.Println(Contains([]any{[]int{1}}, any([]int{1})))
```

O segundo compara duas slices escondidas em `any`, e o programa para com `comparing uncomparable type []int`.

## Uma restrição própria

Uma interface usada como restrição pode listar tipos, separados por `|`. O `~` na frente de um tipo inclui também os tipos definidos a partir dele, como um `type Dollars float64`:

```go
type Number interface {
	~int | ~int64 | ~float64
}

func Sum[T Number](values []T) T {
	var total T
	for _, v := range values {
		total += v
	}
	return total
}

type Dollars float64

fmt.Println(Sum([]int{1, 2, 3}))
fmt.Println(Sum([]Dollars{9.90, 0.10}))
```

Agora `+` vale dentro de `Sum`, porque todos os tipos da lista o aceitam. E o `var total T` cria o valor zero do tipo que vier, seja `0` ou `0.0`.

Uma interface com lista de tipos só pode ser usada como restrição, nunca como tipo de uma variável. Uma interface comum, de métodos, serve para as duas coisas: `[T fmt.Stringer]` aceita qualquer tipo com `String() string`.

## Tipos genéricos

Structs também podem ter parâmetros de tipo. Uma pilha, escrita uma vez, serve para guardar qualquer coisa:

```go
type Stack[T any] struct {
	items []T
}

func (s *Stack[T]) Push(v T) {
	s.items = append(s.items, v)
}

func (s *Stack[T]) Pop() (T, bool) {
	var zero T
	if len(s.items) == 0 {
		return zero, false
	}
	n := len(s.items) - 1
	top := s.items[n]
	s.items[n] = zero
	s.items = s.items[:n]
	return top, true
}

var s Stack[string]
s.Push("a")
s.Push("b")
fmt.Println(s.Pop())
fmt.Println(s.Pop())
fmt.Println(s.Pop())
```

O `s.items[n] = zero` parece sobrar, e não sobra. Cortar a slice não apaga nada: o item continua no array, fora do alcance de quem usa a pilha, e o coletor de lixo não pode soltar o que ele aponta. Zerar a casa antes do corte resolve.

Ao usar o tipo, o parâmetro vai entre colchetes, `Stack[string]`, porque não há argumento de onde deduzi-lo. Os métodos repetem o parâmetro no receptor, `(s *Stack[T])`. Até o Go 1.26, eles não podiam ter parâmetros de tipo próprios; o Go 1.27 passou a aceitar métodos genéricos, mas só em módulos que declaram essa versão, o que não é o caso dos exercícios deste app.

## Quando o tipo não dá para deduzir

Para descobrir cada parâmetro de tipo, o Go põe o tipo que a função pede ao lado do tipo que recebeu e vê o que falta para os dois serem iguais. Se o parâmetro é `[]T` e o argumento é `[]string`, `T` é `string`. O mesmo vale quando a função é guardada numa variável de tipo conhecido:

```figure type-inference
O Go preenche os parâmetros de tipo olhando os argumentos, um por um.
```

O lugar para onde vai o **resultado** não entra na conta. Uma função que usa o parâmetro de tipo apenas no retorno precisa do tipo escrito na chamada:

```go,compile_fail,erro:cannot infer T
func Zero[T any]() T {
	var z T
	return z
}

fmt.Println(Zero())
```

Com `Zero[int]()` ou `Zero[string]()`, o programa compila. Escrever `var n int = Zero()` não ajuda: continua a faltar o tipo.

## Funções como argumento

Os genéricos combinam bem com funções passadas como argumento. Um `Map` que transforma cada elemento de uma slice tem dois parâmetros de tipo, o de entrada e o de saída:

```go
func Map[E, S any](list []E, f func(E) S) []S {
	out := make([]S, 0, len(list))
	for _, v := range list {
		out = append(out, f(v))
	}
	return out
}

names := []string{"ana", "bruno"}
fmt.Println(Map(names, strings.ToUpper))
fmt.Println(Map(names, func(s string) int { return len(s) }))
```

Os pacotes `slices` e `maps`, que você usou nos capítulos anteriores, são escritos exatamente assim: `slices.Contains`, `slices.Max` e `maps.Keys` são funções genéricas da biblioteca padrão. A última devolve um iterador, que é o assunto do próximo capítulo.

## Quando usar

Genéricos resolvem um problema específico: o **mesmo código** repetido para tipos diferentes, em geral com coleções (slices, mapas, pilhas, filas) e operações sobre elas. Antes de criar um, confira se já não existe em `slices`, `maps` ou `cmp`.

Quando o que muda entre os tipos é o **comportamento** (cada forma calcula a área do seu jeito), a ferramenta é uma interface de métodos, como no capítulo de interfaces. E quando há um tipo só, uma função comum é mais fácil de ler. Comece sem genéricos e introduza-os quando aparecer a segunda cópia de uma função.

Não conte com eles para ganhar velocidade. O compilador não faz uma cópia da função para cada tipo, e sim uma por **forma na memória**: `float64` e `Dollars`, que é feito dele, dividem a mesma, e todos os ponteiros dividem outra. Quando a função precisa saber o tipo de verdade, para chamar um método, por exemplo, ela o procura numa tabela que recebe junto com os argumentos. O executável cresce pouco, e o preço é que uma função genérica pode ser um pouco mais lenta que a mesma escrita à mão para um tipo só.
