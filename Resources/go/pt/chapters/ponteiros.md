## Um endereço

Toda variável mora num lugar da memória. Um **ponteiro** é um valor que guarda esse lugar, o endereço de outra variável. O operador `&` pega o endereço; o tipo de um ponteiro para `int` é `*int`; e o operador `*` na frente de um ponteiro chega ao valor apontado:

```go
x := 10
p := &x
fmt.Println(*p)
*p = 20
fmt.Println(x)
```

```memoria
main
  x: 20
  p: -> main.x
```

Mudar `*p` mudou `x`, porque os dois são o mesmo lugar. O `*` tem dois papéis que se confundem no começo: num tipo (`*int`), quer dizer "ponteiro para"; numa expressão (`*p`), quer dizer "o valor apontado por".

## Por que existem

Em Go, tudo é passado por **valor**: uma função recebe uma cópia do argumento. Isso é ótimo para raciocinar (a função não mexe no que você passou), mas às vezes você quer justamente que ela mexa:

```go
func Dobrar(n int) {
	n *= 2
}

func DobrarNoLugar(n *int) {
	*n *= 2
}

v := 5
Dobrar(v)
fmt.Println(v)
DobrarNoLugar(&v)
fmt.Println(v)
```

```memoria
--- dentro de DobrarNoLugar
main
  v: 10
DobrarNoLugar
  n: -> main.v
```

A função recebeu uma cópia do **endereço**, e pelo endereço alterou o original. Os dois motivos para usar um ponteiro são esses: a função precisa alterar o valor de quem chamou, ou o valor é grande e copiá-lo a cada chamada seria desperdício.

## nil e o pânico

O valor zero de um ponteiro é `nil`: ele não aponta para nada. Seguir um ponteiro `nil` é o pânico mais famoso de Go:

```go,should_panic
var p *int
fmt.Println(p == nil)
fmt.Println(*p)
```

Uma função que recebe um ponteiro e pode recebê-lo `nil` confere antes de usar. Muitas vezes, porém, a melhor saída é não usar ponteiro: um valor nunca é `nil`.

## new e o endereço de um literal

O `new(T)` cria uma variável do tipo `T` com o valor zero e devolve o endereço dela. Mais comum é pegar o endereço de um literal de struct direto:

```go
type Ponto struct{ X, Y int }

contador := new(int)
*contador++
p := &Ponto{X: 1, Y: 2}
p.X = 10
fmt.Println(*contador, *p)
```

Repare em `p.X`: com um ponteiro para struct, o Go segue o ponteiro sozinho, e não é preciso escrever `(*p).X`.

Desde o Go 1.26, o `new` também aceita um valor no lugar do tipo: `new(42)` cria um `int` que já começa em 42 e devolve o endereço dele. Como toda mudança na linguagem, isso só vale em módulos que declaram `go 1.26` ou mais; nos exercícios deste app, que declaram `go 1.25`, o compilador recusa.

E é seguro devolver o endereço de uma variável local. Em C, isso seria um ponteiro para memória já liberada; em Go, o compilador percebe que a variável continua sendo usada depois que a função termina e a coloca no heap, onde o coletor de lixo cuida dela:

```go
type Ponto struct{ X, Y int }

func NovoPonto(x, y int) *Ponto {
	p := Ponto{X: x, Y: y}
	return &p
}

a := NovoPonto(3, 4)
fmt.Println(a.X, a.Y)
```

## Receptores por ponteiro

O capítulo de structs mostrou métodos com receptor por valor, que recebem uma cópia da struct. Um método que precisa **alterar** a struct usa um receptor por ponteiro, `(c *Conta)`:

```go
type Conta struct{ Saldo int }

func (c Conta) DepositarNaCopia(v int) { c.Saldo += v }

func (c *Conta) Depositar(v int) { c.Saldo += v }

conta := Conta{}
conta.DepositarNaCopia(50)
fmt.Println(conta.Saldo)
conta.Depositar(50)
fmt.Println(conta.Saldo)
```

Repare que `conta.Depositar(50)` funcionou sem `&`: o Go pega o endereço sozinho para chamar um método de ponteiro. Para isso, o valor precisa ser **endereçável**, ou seja, ter um lugar fixo de onde tirar o endereço: uma variável, um campo dela ou um elemento de slice. O elemento de um mapa e o resultado de uma função não têm, e ali a chamada não compila.

A regra prática: se algum método do tipo precisa de ponteiro, faça **todos** com ponteiro. Misturar confunde quem lê e quebra a implementação de interfaces, como mostra a próxima seção.

## Ponteiros e interfaces

Quem implementa uma interface é o tipo que tem os métodos. Se `Depositar` tem receptor `*Conta`, quem tem esse método é `*Conta`, e não `Conta`:

```go,compile_fail,erro:method Depositar has pointer receiver
type Depositavel interface{ Depositar(int) }

type Conta struct{ Saldo int }

func (c *Conta) Depositar(v int) { c.Saldo += v }

var d Depositavel = Conta{}
d.Depositar(10)
```

O motivo: uma `Conta` guardada numa interface é uma cópia, e um método que altera a cópia enganaria quem chamou. Passe o endereço, `var d Depositavel = &Conta{}`, e o programa compila.

## Slices, mapas e ponteiros

Slices e mapas já carregam um ponteiro por dentro (os capítulos anteriores desenharam isso), e por isso uma função consegue alterar seus elementos sem receber `*[]int` ou `*map`. Ponteiro para slice só aparece quando a função precisa trocar a slice inteira de quem chamou, por exemplo para fazer um `append` que quem chamou veja; e mesmo aí, o estilo de Go prefere devolver a slice nova.

## Valor ou ponteiro?

Não existe regra única, mas estes critérios cobrem quase todos os casos:

- **Precisa alterar?** Receptor e parâmetro por ponteiro.
- **É grande?** Uma struct com dezenas de campos, copiada num laço quente, vale um ponteiro. Uma struct de dois ou três campos, não: copiar é barato, e o valor fica na pilha, sem trabalho para o coletor de lixo.
- **Pode faltar?** Um ponteiro pode ser `nil` para dizer "não tem". Mas um segundo retorno `bool` ou `error` costuma deixar isso mais claro.
- **Tem um `sync.Mutex` dentro?** Sempre ponteiro: copiar uma trava quebra a trava, e o `go vet` avisa.

Na dúvida, comece com valores. Eles são mais fáceis de raciocinar, e o perfilador mostra depois se alguma cópia pesa de verdade.
