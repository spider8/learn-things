## Go não tem enum

Muitas linguagens têm um tipo `enum` para um conjunto fechado de valores: os dias da semana, os estados de um pedido, as cores de um semáforo. Go não tem. O que ele tem é uma combinação de três peças que chega perto: um tipo definido, um bloco de constantes desse tipo e o contador `iota`.

```go
type Estado int

const (
	Pendente Estado = iota
	Pago
	Enviado
	Entregue
)

fmt.Println(Pendente, Pago, Enviado, Entregue)
var e Estado = Enviado
fmt.Println(e == Enviado)
```

Dentro de um bloco `const`, o `iota` vale 0 na primeira constante e sobe um a cada linha de constantes; linhas em branco e comentários não contam. As linhas sem valor repetem a expressão da anterior, então `Pago` é `iota` de novo, agora valendo 1, e assim por diante. Todas são do tipo `Estado`, porque a primeira linha diz o tipo e as outras o herdam.

## Um tipo próprio protege

O tipo `Estado` não é só um apelido para `int`. Uma função que recebe `Estado` recusa um `int` guardado numa variável, e recusa constantes de outro "enum":

```go,compile_fail,erro:as Estado value in argument to Avancar
type Estado int

const (
	Pendente Estado = iota
	Pago
)

type Prioridade int

const Alta Prioridade = 2

func Avancar(e Estado) Estado { return e + 1 }

p := Alta
fmt.Println(Avancar(p))
```

A proteção tem um furo: uma **constante sem tipo**, como o literal `7`, se converte sozinha para `Estado`. `Avancar(7)` compila, mesmo não existindo estado 7. Por isso funções que recebem um valor de fora (de um arquivo, de uma requisição) conferem se ele é válido.

## Um texto para cada valor

Impresso, um `Estado` é só um número. Com um método `String() string`, o `fmt` passa a usar o nome, porque o tipo implementa a interface `fmt.Stringer`:

```go
type Estado int

const (
	Pendente Estado = iota
	Pago
	Enviado
)

func (e Estado) String() string {
	switch e {
	case Pendente:
		return "pendente"
	case Pago:
		return "pago"
	case Enviado:
		return "enviado"
	}
	return fmt.Sprintf("Estado(%d)", int(e))
}

fmt.Println(Pago)
fmt.Printf("pedido %v desde ontem\n", Enviado)
fmt.Println(Estado(9))
```

O caso de fora do `switch` devolve algo útil para valores inválidos, em vez de um texto vazio. E repare no `int(e)` do `Sprintf`: passar o próprio `e` com `%d` funcionaria, mas com `%v` chamaria `String` de novo, sem fim.

Escrito à mão, esse `switch` envelhece: alguém cria uma constante nova, se esquece dele, e o programa passa a imprimir `Estado(3)`. Num projeto de verdade, quem o escreve é a ferramenta `stringer`, do próprio time do Go. Um comentário `//go:generate stringer -type=Estado` no arquivo guarda o comando, e o `go generate` o roda e cria o método a partir das constantes.

## O valor zero tem significado

Toda variável de um tipo começa no valor zero, e para um enum isso é a constante que vale 0. Escolha com cuidado o que fica na primeira posição. Duas saídas comuns: pôr ali o estado inicial natural, como `Pendente`, ou reservá-lo para "não definido", de modo que esquecer de preencher o campo fique visível:

```go
type Cor int

const (
	SemCor Cor = iota
	Vermelho
	Verde
	Azul
)

type Carro struct {
	Modelo string
	Cor    Cor
}

c := Carro{Modelo: "Fusca"}
fmt.Println(c.Cor == SemCor)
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

type Dia int

const (
	Domingo Dia = iota + 1
	Segunda
	Terca
)

fmt.Println(KB, MB, GB)
fmt.Println(Domingo, Segunda, Terca)
```

A comodidade tem um preço. Os números saem da **posição** das linhas, e não do nome delas. Acrescentar uma constante no meio renumera todas as de baixo:

```figure iota-lines
O `iota` conta as linhas. Insira uma no meio e veja os números mudarem.
```

Enquanto os valores vivem só dentro do programa, isso não tem importância: ele é recompilado inteiro, e todos concordam. O problema aparece quando o número sai dele, para um arquivo, um banco ou outro programa. Nesse caso, acrescente sempre no fim, ou escreva os números à mão, sem `iota`. Gravar o texto no lugar do número também resolve.

## Opções que se combinam

Quando os valores podem valer ao mesmo tempo (as permissões de um arquivo, por exemplo), cada constante ocupa um bit, com `1 << iota`, e as combinações são feitas com `|`. Para conferir se uma opção está ligada, use `&`. Para desligar uma, existe o `&^` ("e não"): `minha &^ Escrever` é `minha` sem o bit de `Escrever`. E o `^` inverte: liga o que estava desligado e desliga o que estava ligado.

```go
type Permissao uint8

const (
	Ler Permissao = 1 << iota
	Escrever
	Executar
)

func (p Permissao) Tem(outra Permissao) bool {
	return p&outra != 0
}

minha := Ler | Escrever
fmt.Println(Ler, Escrever, Executar, minha)
fmt.Println(minha.Tem(Escrever), minha.Tem(Executar))
```

Esse `Tem` serve para uma opção de cada vez. Com uma combinação, `minha.Tem(Escrever | Executar)`, ele devolve `true` se **alguma** das duas estiver ligada, e não só quando as duas estão. Para exigir todas, compare com o que foi pedido: `p&outra == outra`. A figura começa justamente num caso em que as duas perguntas discordam:

```figure bit-flags
Cada opção é um bit: ligue, junte, tire, e veja a diferença entre ter alguma e ter todas.
```

## Conferir um valor de fora

Um enum que chega como texto (de um arquivo de configuração, de uma linha de comando) precisa ser convertido e validado. Um mapa do texto para o valor, e um erro para o que não está nele, cobre o caso (num programa de verdade, o mapa ficaria numa variável do pacote, criada uma vez só):

```go
type Nivel int

const (
	Debug Nivel = iota
	Info
	Alerta
	Erro
)

func LerNivel(texto string) (Nivel, error) {
	niveis := map[string]Nivel{
		"debug": Debug, "info": Info, "alerta": Alerta, "erro": Erro,
	}
	n, ok := niveis[strings.ToLower(texto)]
	if !ok {
		return 0, fmt.Errorf("nível desconhecido: %q", texto)
	}
	return n, nil
}

fmt.Println(LerNivel("ALERTA"))
fmt.Println(LerNivel("pânico"))
```

## O switch não confere se faltou um caso

O compilador do Go não avisa quando um `switch` sobre um enum esquece uma das constantes: o caso esquecido simplesmente não faz nada. Dois hábitos ajudam. Sempre ter um `default` que trate o valor inesperado, com um erro ou um pânico explícito. E, num projeto de verdade, rodar um linter como o `exhaustive`, que faz a conferência que o compilador não faz.

```go,should_panic
type Semaforo int

const (
	Verde Semaforo = iota
	Amarelo
	Vermelho
)

func Proximo(s Semaforo) Semaforo {
	switch s {
	case Verde:
		return Amarelo
	case Amarelo:
		return Vermelho
	case Vermelho:
		return Verde
	default:
		panic(fmt.Sprintf("semáforo inválido: %d", int(s)))
	}
}

fmt.Println(Proximo(Vermelho))
fmt.Println(Proximo(Semaforo(5)))
```
