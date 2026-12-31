## Um endereço

Toda variável mora num lugar da memória. Um **ponteiro** é um valor que guarda esse lugar, o endereço de outra variável. O operador `&` pega o endereço; o tipo de um ponteiro para `int` é `*int`; e o operador `*` na frente de um ponteiro chega ao valor apontado:

```go
x := 10
p := &x
fmt.Println(*p)
*p = 20
fmt.Println(x)
```

Mudar `*p` mudou `x`, porque os dois são o mesmo lugar:

```figure pointer-steps
Um ponteiro é uma variável cujo valor é um endereço. Siga a seta.
```

O `*` tem dois papéis que se confundem no começo: num tipo (`*int`), quer dizer "ponteiro para"; numa expressão (`*p`), quer dizer "o valor apontado por".

Dois ponteiros se comparam com `==`, e o que se compara é o **endereço**, não o que há nele. E não existe conta com ponteiros: em C, `p++` anda para a posição seguinte da memória; em Go, isso não compila. Um ponteiro sempre aponta para uma variável de verdade ou para nada.

## Por que existem

Em Go, tudo é passado por **valor**: uma função recebe uma cópia do argumento. Isso é ótimo para raciocinar (a função não mexe no que você passou), mas às vezes você quer justamente que ela mexa:

```go
func Double(n int) {
	n *= 2
}

func DoubleInPlace(n *int) {
	*n *= 2
}

v := 5
Double(v)
fmt.Println(v)
DoubleInPlace(&v)
fmt.Println(v)
```

```memoria
--- dentro de DoubleInPlace
main
  v: 10
DoubleInPlace
  n: -> main.v
```

A função recebeu uma cópia do **endereço**, e pelo endereço alterou o original. Esse é o primeiro motivo para usar um ponteiro: a função precisa alterar o valor de quem chamou. O segundo é evitar a cópia de um valor grande a cada chamada, e ele pesa menos do que parece, como mostra a seção sobre a pilha e o heap.

## nil e o pânico

O valor zero de um ponteiro é `nil`: ele não aponta para nada. Seguir um ponteiro `nil` é o pânico mais famoso de Go:

```go,should_panic
var p *int
fmt.Println(p == nil)
fmt.Println(*p)
```

Uma função que recebe um ponteiro e pode recebê-lo `nil` confere antes de usar. Muitas vezes, porém, a melhor saída é não usar ponteiro: um `int`, um texto ou uma struct nunca são `nil`.

## new e o endereço de um literal

O `new(T)` cria uma variável do tipo `T` com o valor zero e devolve o endereço dela. Mais comum é pegar o endereço de um literal de struct direto:

```go
type Point struct{ X, Y int }

counter := new(int)
*counter++
p := &Point{X: 1, Y: 2}
p.X = 10
fmt.Println(*counter, *p)
```

Repare em `p.X`: com um ponteiro para struct, o Go segue o ponteiro sozinho, e não é preciso escrever `(*p).X`.

Desde o Go 1.26, o `new` também aceita um valor no lugar do tipo: `new(42)` cria um `int` que já começa em 42 e devolve o endereço dele. Como toda mudança na linguagem, isso só vale em módulos que declaram `go 1.26` ou mais; nos exercícios deste app, que declaram `go 1.25`, o compilador recusa.

E é seguro devolver o endereço de uma variável local. Em C, isso seria um ponteiro para memória já liberada; em Go, o compilador percebe que a variável continua em uso depois que a função termina, e a guarda num lugar que sobrevive a ela. A seção sobre a pilha e o heap mostra como:

```go
type Point struct{ X, Y int }

func NewPoint(x, y int) *Point {
	p := Point{X: x, Y: y}
	return &p
}

a := NewPoint(3, 4)
fmt.Println(a.X, a.Y)
```

## Receptores por ponteiro

O capítulo de structs mostrou métodos com receptor por valor, que recebem uma cópia da struct. Um método que precisa **alterar** a struct usa um receptor por ponteiro, `(a *Account)`:

```go
type Account struct{ Balance int }

func (a Account) DepositIntoCopy(v int) { a.Balance += v }

func (a *Account) Deposit(v int) { a.Balance += v }

account := Account{}
account.DepositIntoCopy(50)
fmt.Println(account.Balance)
account.Deposit(50)
fmt.Println(account.Balance)
```

Repare que `account.Deposit(50)` funcionou sem `&`: o Go pega o endereço sozinho para chamar um método de ponteiro. Para isso, o valor precisa ser **endereçável**, ou seja, ter um lugar fixo de onde tirar o endereço: uma variável, um campo dela ou um elemento de slice. O elemento de um mapa e o resultado de uma função não têm, e ali a chamada não compila.

Um método com receptor ponteiro pode até ser chamado num ponteiro `nil`. A chamada funciona, porque o receptor é só mais um parâmetro; o pânico só vem se o método ler um campo. Alguns tipos usam isso para que `nil` tenha um comportamento útil:

```go
type List struct {
	Value   int
	Next *List
}

func (l *List) Size() int {
	if l == nil {
		return 0
	}
	return 1 + l.Next.Size()
}

var empty *List
fmt.Println(empty.Size(), (&List{1, &List{2, nil}}).Size())
```

A regra prática: se algum método do tipo precisa de ponteiro, faça **todos** com ponteiro. Misturar confunde quem lê e quebra a implementação de interfaces, como mostra a próxima seção.

## Ponteiros e interfaces

Quem implementa uma interface é o tipo que tem os métodos. Se `Deposit` tem receptor `*Account`, quem tem esse método é `*Account`, e não `Account`:

```go,compile_fail,erro:method Deposit has pointer receiver
type Depositor interface{ Deposit(int) }

type Account struct{ Balance int }

func (a *Account) Deposit(v int) { a.Balance += v }

var d Depositor = Account{}
d.Deposit(10)
```

O motivo: uma `Account` guardada numa interface é uma cópia, e um método que altera a cópia enganaria quem chamou. Passe o endereço, `var d Depositor = &Account{}`, e o programa compila.

A especificação resume isso no **conjunto de métodos** de cada tipo. O de `Account` tem só os métodos com receptor `Account`. O de `*Account` tem os dois, porque de um ponteiro sempre se chega ao valor. A chamada `account.Deposit(50)` da seção anterior não contradiz a regra: ela é um atalho para `(&account).Deposit(50)`, e só existe porque `account` é uma variável. Dentro da interface não há variável nenhuma:

```figure method-set
Quem satisfaz a interface: três combinações compilam, uma não.
```

## Slices, mapas e ponteiros

Slices e mapas já carregam um ponteiro por dentro (os capítulos anteriores desenharam isso), e por isso uma função consegue alterar seus elementos sem receber `*[]int` ou `*map`. Ponteiro para slice só aparece quando a função precisa trocar a slice inteira de quem chamou, por exemplo para fazer um `append` que quem chamou veja; e mesmo aí, o estilo de Go prefere devolver a slice nova.

O perigo está em guardar o endereço de um **elemento**. Quando a slice cresce, o `append` pode copiar tudo para um array novo, e o ponteiro continua no velho:

```go
type Card struct{ Name string }

cards := []Card{{"Ana"}}
p := &cards[0]
cards = append(cards, Card{"Bia"})
p.Name = "Zé"
fmt.Println(cards[0].Name, p.Name)
```

```memoria
main
  cards: -> new len 2, cap 2
  p: -> old[0]
heap
  old: ["Zé"]
  new: ["Ana" "Bia"]
```

Nada falhou, e a mudança se perdeu. Guarde o índice, e não o ponteiro, ou use uma `[]*Card`, em que o que se copia é o endereço de cada ficha.

## Pilha ou heap

Uma variável pode morar em dois lugares. A **pilha** guarda as variáveis das funções em andamento: cada chamada ganha um quadro, e quando ela volta o quadro inteiro some de uma vez, de graça. O **heap** guarda o que precisa sobreviver à chamada. Ali nada some sozinho: alguém tem de descobrir quando um valor não é mais usado, e em Go esse alguém é o coletor de lixo.

Quem escolhe é o compilador, e não você. Ele analisa o programa para saber se o endereço da variável pode ser usado depois que a função volta, no que se chama *análise de escape*. Se consegue provar que não, a variável fica na pilha. Se não consegue, vai para o heap. Nem o `&` nem o `new` decidem nada:

```figure escape-analysis
O `&` não manda a variável para o heap. O que manda é ela continuar viva depois da função.
```

Você pode perguntar ao compilador o que ele decidiu. A opção `-m` faz isso. Num arquivo com quatro funções pequenas, a resposta é esta, com o número de cada linha:

```
$ go build -gcflags=-m .
./main.go:13:2: moved to heap: p
./main.go:24:7: &Point{...} does not escape
./main.go:30:9: func literal escapes to heap
./main.go:34:11: make([]int, 3) does not escape
```

A primeira linha é a variável cujo endereço foi devolvido. A segunda, um `&Point{…}` usado só dentro da função, que fica na pilha apesar do `&`. A terceira, uma closure devolvida, que leva para o heap também a variável que ela captura. O argumento de um `fmt.Println` costuma escapar, porque vira um `any` e o compilador não sabe o que será feito dele.

A diferença tem preço. Num M4 Pro, passar uma struct de 24 bytes por valor leva 1,8 nanossegundo; criar a mesma struct no heap e devolver o ponteiro leva 5,8, e ainda deixa trabalho para o coletor. Por isso trocar um valor pequeno por um ponteiro "para não copiar" costuma deixar o programa mais **lento**.

É uma decisão do compilador, que muda de uma versão para outra e nunca muda o resultado do programa. Escreva o código mais claro, e só olhe a saída do `-m` quando uma medição mostrar que as alocações pesam.

## Valor ou ponteiro?

Não existe regra única, mas estes critérios cobrem quase todos os casos:

- **Precisa alterar?** Receptor e parâmetro por ponteiro.
- **É grande?** Uma struct com dezenas de campos, copiada num laço quente, vale um ponteiro. Uma struct de dois ou três campos, não: copiar é barato, e o valor fica na pilha.
- **Pode faltar?** Um ponteiro pode ser `nil` para dizer "não tem". Mas um segundo retorno `bool` ou `error` costuma deixar isso mais claro.
- **Tem um `sync.Mutex` dentro?** Sempre ponteiro: copiar uma trava quebra a trava, e o `go vet` avisa.

Na dúvida, comece com valores. Eles são mais fáceis de raciocinar, e o perfilador mostra depois se alguma cópia pesa de verdade.
