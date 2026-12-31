## Go não tem enum

Muitas linguagens têm um tipo `enum` para um conjunto fechado de valores: os dias da semana, os estados de um pedido, as cores de um semáforo. Go não tem. O que ele tem é uma combinação de três peças que chega perto: um tipo definido, um bloco de constantes desse tipo e o contador `iota`.

```go
type Status int

const (
	Pending Status = iota
	Paid
	Shipped
	Delivered
)

fmt.Println(Pending, Paid, Shipped, Delivered)
var s Status = Shipped
fmt.Println(s == Shipped)
```

Dentro de um bloco `const`, o `iota` vale 0 na primeira constante e sobe um a cada linha de constantes; linhas em branco e comentários não contam. As linhas sem valor repetem a expressão da anterior, então `Paid` é `iota` de novo, agora valendo 1, e assim por diante. Todas são do tipo `Status`, porque a primeira linha diz o tipo e as outras o herdam.

## Um tipo próprio protege

O tipo `Status` não é só um apelido para `int`. Uma função que recebe `Status` recusa um `int` guardado numa variável, e recusa constantes de outro "enum":

```go,compile_fail,erro:as Status value in argument to Advance
type Status int

const (
	Pending Status = iota
	Paid
)

type Priority int

const High Priority = 2

func Advance(s Status) Status { return s + 1 }

p := High
fmt.Println(Advance(p))
```

A proteção tem um furo: uma **constante sem tipo**, como o literal `7`, se converte sozinha para `Status`. `Advance(7)` compila, mesmo não existindo estado 7. Por isso funções que recebem um valor de fora (de um arquivo, de uma requisição) conferem se ele é válido.

## Um texto para cada valor

Impresso, um `Status` é só um número. Com um método `String() string`, o `fmt` passa a usar o nome, porque o tipo implementa a interface `fmt.Stringer`:

```go
type Status int

const (
	Pending Status = iota
	Paid
	Shipped
)

func (s Status) String() string {
	switch s {
	case Pending:
		return "pendente"
	case Paid:
		return "pago"
	case Shipped:
		return "enviado"
	}
	return fmt.Sprintf("Status(%d)", int(s))
}

fmt.Println(Paid)
fmt.Printf("pedido %v desde ontem\n", Shipped)
fmt.Println(Status(9))
```

O caso de fora do `switch` devolve algo útil para valores inválidos, em vez de um texto vazio. E repare no `int(s)` do `Sprintf`: passar o próprio `s` com `%d` funcionaria, mas com `%v` chamaria `String` de novo, sem fim.

Escrito à mão, esse `switch` envelhece: alguém cria uma constante nova, se esquece dele, e o programa passa a imprimir `Status(3)`. Num projeto de verdade, quem o escreve é a ferramenta `stringer`, do próprio time do Go. Um comentário `//go:generate stringer -type=Status` no arquivo guarda o comando, e o `go generate` o roda e cria o método a partir das constantes.

## O valor zero tem significado

Toda variável de um tipo começa no valor zero, e para um enum isso é a constante que vale 0. Escolha com cuidado o que fica na primeira posição. Duas saídas comuns: pôr ali o estado inicial natural, como `Pending`, ou reservá-lo para "não definido", de modo que esquecer de preencher o campo fique visível:

```go
type Color int

const (
	NoColor Color = iota
	Red
	Green
	Blue
)

type Car struct {
	Model string
	Color Color
}

c := Car{Model: "Fusca"}
fmt.Println(c.Color == NoColor)
```

## Pular valores e começar de outro número

O `iota` faz parte de uma expressão como outra qualquer. O `_` descarta uma posição, e uma conta muda a sequência:

```go
const (
	_  = iota
	KB = 1 << (10 * iota)
	MB
	GB
)

type Day int

const (
	Sunday Day = iota + 1
	Monday
	Tuesday
)

fmt.Println(KB, MB, GB)
fmt.Println(Sunday, Monday, Tuesday)
```

A comodidade tem um preço. Os números saem da **posição** das linhas, e não do nome delas. Acrescentar uma constante no meio renumera todas as de baixo:

```figure iota-lines
O `iota` conta as linhas. Insira uma no meio e veja os números mudarem.
```

Enquanto os valores vivem só dentro do programa, isso não tem importância: ele é recompilado inteiro, e todos concordam. O problema aparece quando o número sai dele, para um arquivo, um banco ou outro programa. Nesse caso, acrescente sempre no fim, ou escreva os números à mão, sem `iota`. Gravar o texto no lugar do número também resolve.

## Opções que se combinam

Quando os valores podem valer ao mesmo tempo (as permissões de um arquivo, por exemplo), cada constante ocupa um bit, com `1 << iota`, e as combinações são feitas com `|`. Para conferir se uma opção está ligada, use `&`. Para desligar uma, existe o `&^` ("e não"): `mine &^ Write` é `mine` sem o bit de `Write`. E o `^` inverte: liga o que estava desligado e desliga o que estava ligado.

```go
type Permission uint8

const (
	Read Permission = 1 << iota
	Write
	Execute
)

func (p Permission) Has(other Permission) bool {
	return p&other != 0
}

mine := Read | Write
fmt.Println(Read, Write, Execute, mine)
fmt.Println(mine.Has(Write), mine.Has(Execute))
```

Esse `Has` serve para uma opção de cada vez. Com uma combinação, `mine.Has(Write | Execute)`, ele devolve `true` se **alguma** das duas estiver ligada, e não só quando as duas estão. Para exigir todas, compare com o que foi pedido: `p&other == other`. A figura começa justamente num caso em que as duas perguntas discordam:

```figure bit-flags
Cada opção é um bit: ligue, junte, tire, e veja a diferença entre ter alguma e ter todas.
```

## Conferir um valor de fora

Um enum que chega como texto (de um arquivo de configuração, de uma linha de comando) precisa ser convertido e validado. Um mapa do texto para o valor, e um erro para o que não está nele, cobre o caso (num programa de verdade, o mapa ficaria numa variável do pacote, criada uma vez só):

```go
type Level int

const (
	Debug Level = iota
	Info
	Warning
	Error
)

func ParseLevel(text string) (Level, error) {
	levels := map[string]Level{
		"debug": Debug, "info": Info, "alerta": Warning, "erro": Error,
	}
	l, ok := levels[strings.ToLower(text)]
	if !ok {
		return 0, fmt.Errorf("nível desconhecido: %q", text)
	}
	return l, nil
}

fmt.Println(ParseLevel("ALERTA"))
fmt.Println(ParseLevel("pânico"))
```

## O switch não confere se faltou um caso

O compilador do Go não avisa quando um `switch` sobre um enum esquece uma das constantes: o caso esquecido simplesmente não faz nada. Dois hábitos ajudam. Sempre ter um `default` que trate o valor inesperado, com um erro ou um pânico explícito. E, num projeto de verdade, rodar um linter como o `exhaustive`, que faz a conferência que o compilador não faz.

```go,should_panic
type TrafficLight int

const (
	Green TrafficLight = iota
	Yellow
	Red
)

func Next(t TrafficLight) TrafficLight {
	switch t {
	case Green:
		return Yellow
	case Yellow:
		return Red
	case Red:
		return Green
	default:
		panic(fmt.Sprintf("semáforo inválido: %d", int(t)))
	}
}

fmt.Println(Next(Red))
fmt.Println(Next(TrafficLight(5)))
```
