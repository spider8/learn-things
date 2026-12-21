## A mesma função para vários tipos

Imagine uma função que diz se um valor está numa slice. Para `[]int` ela é um laço simples; para `[]string`, o mesmo laço com outro tipo; para `[]float64`, de novo. Antes dos genéricos, ou se copiava a função para cada tipo, ou se usava `any` e se perdia a checagem do compilador.

Com **parâmetros de tipo**, a função é escrita uma vez, com o tipo como parâmetro entre colchetes:

```go
func Contem[T comparable](lista []T, alvo T) bool {
	for _, v := range lista {
		if v == alvo {
			return true
		}
	}
	return false
}

fmt.Println(Contem([]int{3, 7, 9}, 7))
fmt.Println(Contem([]string{"go", "rust"}, "zig"))
```

`T` é o parâmetro de tipo, e `comparable` é a **restrição**: o que `T` precisa saber fazer. Aqui, ser comparável com `==`, porque o laço compara. Na chamada, o compilador deduz `T` pelos argumentos: `int` na primeira, `string` na segunda. E ele continua checando tudo: misturar tipos não compila.

```go,compile_fail,erro:cannot use "sete"
func Contem[T comparable](lista []T, alvo T) bool {
	for _, v := range lista {
		if v == alvo {
			return true
		}
	}
	return false
}

fmt.Println(Contem([]int{3, 7, 9}, "sete"))
```

## Restrições são interfaces

Uma restrição é uma interface. A mais aberta é `any`, que aceita qualquer tipo, mas por isso mesmo não garante operação nenhuma além de atribuir e passar adiante:

```go,compile_fail,erro:cannot use operator
func Maior[T any](a, b T) T {
	if a > b {
		return a
	}
	return b
}

fmt.Println(Maior(3, 8))
```

Nem todo tipo tem `>`: um mapa, por exemplo, não tem. Para comparar com `<` e `>`, a biblioteca padrão tem a restrição `cmp.Ordered`, que reúne os inteiros, os números de ponto flutuante e os textos:

```go
func Maior[T cmp.Ordered](a, b T) T {
	if a > b {
		return a
	}
	return b
}

fmt.Println(Maior(3, 8), Maior(2.5, -1.0))
fmt.Println(Maior("abacaxi", "banana"))
```

Essa função existe pronta na linguagem desde o Go 1.21: `max(3, 8)` e `min(3, 8)` aceitam os mesmos tipos, sem import.

## Uma restrição própria

Uma interface usada como restrição pode listar tipos, separados por `|`. O `~` na frente de um tipo inclui também os tipos definidos a partir dele, como um `type Reais float64`:

```go
type Numero interface {
	~int | ~int64 | ~float64
}

func Soma[T Numero](valores []T) T {
	var total T
	for _, v := range valores {
		total += v
	}
	return total
}

type Reais float64

fmt.Println(Soma([]int{1, 2, 3}))
fmt.Println(Soma([]Reais{9.90, 0.10}))
```

Agora `+` vale dentro de `Soma`, porque todos os tipos da lista o aceitam. E o `var total T` cria o valor zero do tipo que vier, seja `0` ou `0.0`.

Uma interface com lista de tipos só pode ser usada como restrição, nunca como tipo de uma variável. Uma interface comum, de métodos, serve para as duas coisas: `[T fmt.Stringer]` aceita qualquer tipo com `String() string`.

## Tipos genéricos

Structs também podem ter parâmetros de tipo. Uma pilha, escrita uma vez, serve para guardar qualquer coisa:

```go
type Pilha[T any] struct {
	itens []T
}

func (p *Pilha[T]) Empilhar(v T) {
	p.itens = append(p.itens, v)
}

func (p *Pilha[T]) Desempilhar() (T, bool) {
	var zero T
	if len(p.itens) == 0 {
		return zero, false
	}
	topo := p.itens[len(p.itens)-1]
	p.itens = p.itens[:len(p.itens)-1]
	return topo, true
}

var p Pilha[string]
p.Empilhar("a")
p.Empilhar("b")
fmt.Println(p.Desempilhar())
fmt.Println(p.Desempilhar())
fmt.Println(p.Desempilhar())
```

Ao usar o tipo, o parâmetro vai entre colchetes, `Pilha[string]`, porque não há argumento de onde deduzi-lo. Os métodos repetem o parâmetro no receptor, `(p *Pilha[T])`. Até o Go 1.26, eles não podiam ter parâmetros de tipo próprios; o Go 1.27 passou a aceitar métodos genéricos, mas só em módulos que declaram essa versão, o que não é o caso dos exercícios deste app.

## Quando o tipo não dá para deduzir

A dedução olha só os argumentos. Uma função que usa o parâmetro de tipo apenas no retorno precisa do tipo escrito na chamada:

```go,compile_fail,erro:cannot infer T
func Zero[T any]() T {
	var z T
	return z
}

fmt.Println(Zero())
```

Com `Zero[int]()` ou `Zero[string]()`, o programa compila.

## Funções como argumento

Os genéricos combinam bem com funções passadas como argumento. Um `Mapear` que transforma cada elemento de uma slice tem dois parâmetros de tipo, o de entrada e o de saída:

```go
func Mapear[E, S any](lista []E, f func(E) S) []S {
	saida := make([]S, 0, len(lista))
	for _, v := range lista {
		saida = append(saida, f(v))
	}
	return saida
}

nomes := []string{"ana", "bruno"}
fmt.Println(Mapear(nomes, strings.ToUpper))
fmt.Println(Mapear(nomes, func(s string) int { return len(s) }))
```

Os pacotes `slices` e `maps`, que você usou nos capítulos anteriores, são escritos exatamente assim: `slices.Contains`, `slices.Max` e `maps.Keys` são funções genéricas da biblioteca padrão.

## Quando usar

Genéricos resolvem um problema específico: o **mesmo código** repetido para tipos diferentes, em geral com coleções (slices, mapas, pilhas, filas) e operações sobre elas. Antes de criar um, confira se já não existe em `slices`, `maps` ou `cmp`.

Quando o que muda entre os tipos é o **comportamento** (cada forma calcula a área do seu jeito), a ferramenta é uma interface de métodos, como no capítulo de interfaces. E quando há um tipo só, uma função comum é mais fácil de ler. Comece sem genéricos e introduza-os quando aparecer a segunda cópia de uma função.
