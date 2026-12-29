## Um contrato de métodos

O capítulo anterior terminou com um problema: um `Funcionario` não é uma `Pessoa`, e uma função que pede uma `Pessoa` não aceita outro tipo. Muitas vezes, porém, uma função não se importa com o tipo do que recebe, só com o que ele sabe fazer. Uma função que soma áreas só precisa que cada coisa saiba dizer a sua área.

Uma **interface** descreve exatamente isso: uma lista de métodos. Qualquer tipo que tenha esses métodos pode ser usado onde a interface é pedida.

```go
type Forma interface {
	Area() float64
}

type Retangulo struct {
	Largura, Altura float64
}

func (r Retangulo) Area() float64 {
	return r.Largura * r.Altura
}

type Circulo struct {
	Raio float64
}

func (c Circulo) Area() float64 {
	return math.Pi * c.Raio * c.Raio
}

func AreaTotal(a, b Forma) float64 {
	return a.Area() + b.Area()
}

total := AreaTotal(Retangulo{Largura: 3, Altura: 2}, Circulo{Raio: 1})
fmt.Printf("%.2f\n", total)
```

`AreaTotal` não sabe nada de retângulos nem de círculos. Ela recebe duas `Forma`, chama `Area` em cada uma, e quem decide qual código roda é o tipo do valor que chegou. Amanhã, um `Triangulo` com um método `Area() float64` funciona com ela sem mudar uma linha.

## Implementação implícita

Repare no que falta no exemplo: em nenhum lugar está escrito que `Retangulo` implementa `Forma`. Em Java ou C#, uma classe declara as interfaces que implementa; em Go, não existe essa declaração. Um tipo satisfaz uma interface simplesmente por ter os métodos dela, com os mesmos nomes e os mesmos tipos.

A consequência é que as duas partes não precisam se conhecer. Um pacote pode definir uma interface que tipos escritos antes dela, em outros pacotes, já satisfazem. E quem escreve um tipo não precisa prever todas as interfaces em que ele um dia vai caber.

A conferência continua sendo feita na compilação. Usar como `Forma` um tipo sem o método `Area`, ou com um `Area` de outra assinatura, é erro, e a mensagem diz o que falta:

```go,compile_fail,erro:does not implement Forma (missing method Area)
type Forma interface {
	Area() float64
}

type Quadrado struct {
	Lado float64
}

func (q Quadrado) Perimetro() float64 {
	return 4 * q.Lado
}

var f Forma = Quadrado{Lado: 2}
fmt.Println(f)
```

Quando um tipo existe justamente para satisfazer uma interface, uma linha no nível do pacote faz o compilador conferir isso logo na declaração, e não só no dia em que alguém tentar usar: `var _ Forma = Quadrado{}`. O valor vai para o identificador em branco e é descartado; o que interessa é o erro, se houver.

## Duas metades: o tipo e o valor

Uma variável do tipo `Forma` tem de poder guardar um retângulo agora e um círculo depois, que ocupam tamanhos diferentes. O Go resolve isso com um valor de tamanho fixo, duas palavras de memória, 16 bytes num computador de 64 bits. A primeira metade diz qual é o **tipo** do que está dentro. A segunda aponta para o **valor**. Uma interface sem nada dentro tem as duas vazias, e é isso que `nil` quer dizer para ela:

```figure interface-pair
Atribua a `f` e veja as duas metades. Ela só é `nil` com as duas vazias.
```

Guardar um valor numa interface o **copia**, como qualquer atribuição: `f` fica com o seu retângulo, e mudar depois a variável de onde ele veio não mexe na cópia. O resto do capítulo usa essas duas metades. Descobrir o tipo de dentro é ler a primeira, comparar duas interfaces é comparar as duas, e chamar um método é usar a primeira para achar o código e a segunda para achar os dados.

Numa interface com métodos, a primeira metade aponta para uma tabela que o Go monta uma vez para cada par de interface e tipo. Ela diz o tipo e guarda o endereço de cada método que a interface pede. Chamar `f.Area()` é ler na tabela o endereço de `Area` e chamar o que está lá, com o valor como receptor:

```figure dynamic-dispatch
A mesma linha chama duas funções diferentes. A tabela dentro da interface diz qual.
```

O custo é uma leitura a mais e um salto para um endereço que só se conhece na hora. O que pode pesar mais é o que o compilador deixa de fazer: sem saber qual função vai rodar, em geral ele não consegue trocar a chamada pelo corpo dela, e a cópia guardada na interface muitas vezes vai para o heap. Isso só se nota num laço que roda milhões de vezes; no resto do programa, escolha a interface pela clareza.

## Um tipo, várias interfaces

Como nada é declarado, um tipo pode satisfazer quantas interfaces quiser, desde que tenha os métodos de cada uma:

```go
type Forma interface {
	Area() float64
}

type Contorno interface {
	Perimetro() float64
}

type Quadrado struct {
	Lado float64
}

func (q Quadrado) Area() float64      { return q.Lado * q.Lado }
func (q Quadrado) Perimetro() float64 { return 4 * q.Lado }

var f Forma = Quadrado{Lado: 3}
var c Contorno = Quadrado{Lado: 3}
fmt.Println(f.Area(), c.Perimetro())
```

Através de `f`, só o método `Area` está disponível, mesmo que o valor guardado tenha outros: a interface é a lente pela qual o valor é visto. Uma interface também pode embutir outras, como uma struct embute structs: `type Figura interface { Forma; Contorno }` pede os dois métodos.

## Interfaces pequenas

As interfaces mais usadas da biblioteca padrão têm um método só. Duas delas aparecem em quase todo programa Go:

```go,ignore
// Do pacote fmt: qualquer coisa que sabe se descrever como texto.
type Stringer interface {
	String() string
}

// Do pacote io: qualquer coisa em que se pode escrever bytes.
type Writer interface {
	Write(p []byte) (n int, err error)
}
```

O `fmt` confere se o valor que vai imprimir satisfaz `Stringer` e, se satisfaz, usa o método `String` em vez do formato padrão. Basta um método para um tipo seu aparecer do jeito certo em todo `Println`, `Printf` com `%v` e `Sprint`:

```go
type Celsius float64

func (c Celsius) String() string {
	return fmt.Sprintf("%.1f °C", float64(c))
}

temperatura := Celsius(21.5)
fmt.Println("agora:", temperatura)
fmt.Printf("%v e %v\n", temperatura, Celsius(-3))
```

O `io.Writer` é a interface de tudo o que recebe dados: um arquivo, a tela, uma conexão de rede, um bloco de memória, um compactador. O `[]byte` na assinatura é uma sequência de bytes, uma slice, que tem capítulo próprio. Funções como `fmt.Fprintln` escrevem em qualquer `io.Writer`, e por isso o mesmo código de formatação serve para a tela e para um arquivo:

```go
fmt.Fprintln(os.Stdout, "o os.Stdout é um io.Writer")
fmt.Fprintf(os.Stdout, "%d itens\n", 3)
```

Quanto menor a interface, mais tipos a satisfazem e mais útil ela é. Uma interface com dez métodos descreve, na prática, um tipo só, e não abstrai nada. Em Go, a convenção é dar nomes terminados em *-er* às interfaces de um método: `Stringer`, `Writer`, `Reader`.

## Nomes nos parâmetros

Os métodos de uma interface podem ter os parâmetros nomeados ou não, e para o compilador dá no mesmo. Para quem lê, a diferença é grande:

```go,ignore
type Agenda interface {
	Marca(string, string, int) bool
}

type Agenda interface {
	Marca(paciente, medico string, minutos int) bool
}
```

Na primeira forma, é preciso adivinhar qual texto é qual e o que o número mede. A segunda documenta a interface sem nenhum comentário. Os nomes não obrigam os tipos que a satisfazem a usar os mesmos; eles servem para quem lê e para quem vai implementar.

## Descobrir o tipo de dentro

A primeira metade de uma interface sabe o tipo do que está dentro, e dá para perguntar. Para recuperar o valor concreto, usa-se uma **asserção de tipo**, `x.(T)`, com a forma de dois resultados, `v, ok := x.(T)`:

```go
# type Forma interface {
# 	Area() float64
# }
#
# type Retangulo struct {
# 	Largura, Altura float64
# }
#
# func (r Retangulo) Area() float64 { return r.Largura * r.Altura }
#
# type Circulo struct {
# 	Raio float64
# }
#
# func (c Circulo) Area() float64 { return 3.14 * c.Raio * c.Raio }
#
var f Forma = Retangulo{Largura: 2, Altura: 5}
if r, ok := f.(Retangulo); ok {
	fmt.Println("é um retângulo de largura", r.Largura)
}
c, ok := f.(Circulo)
fmt.Println(c, ok)
```

Quando o tipo bate, `ok` é verdadeiro e `r` é o `Retangulo` inteiro, com todos os campos, e não só a lente `Forma`. Quando não bate, `ok` é falso e o primeiro resultado vem com o valor zero do tipo pedido. É o mesmo padrão "valor, ok" do capítulo de funções.

A asserção também existe com um resultado só, `r := f.(Retangulo)`. Nessa forma, um tipo errado não tem como ser avisado por um `ok`, e o programa entra em pânico:

```go,should_panic
var valor any = "quarenta e dois"
n := valor.(int)
fmt.Println(n + 1)
```

Use a forma curta só quando um tipo diferente for um erro de programação, que não deveria acontecer nunca. Em qualquer outra situação, peça o `ok`.

No lugar do tipo pode ir outra **interface**, e aí a pergunta muda: em vez de "você é um `Retangulo`?", ela é "você também tem estes métodos?". É assim que o `fmt` descobre se o que vai imprimir sabe se descrever:

```go
type Celsius float64

func (c Celsius) String() string { return fmt.Sprintf("%.1f °C", float64(c)) }

func Mostra(v any) {
	if s, ok := v.(fmt.Stringer); ok {
		fmt.Println("tem String:", s.String())
		return
	}
	fmt.Println("formato padrão:", v)
}

Mostra(Celsius(21.5))
Mostra(21.5)
```

## O switch de tipos

Quando há vários tipos possíveis, uma sequência de asserções fica repetitiva. O **switch de tipos** testa todos de uma vez, com a palavra `type` no lugar do tipo da asserção:

```go
func Descreve(v any) string {
	switch x := v.(type) {
	case int:
		return fmt.Sprintf("o inteiro %d, cujo dobro é %d", x, x*2)
	case string:
		return fmt.Sprintf("o texto %q, com %d bytes", x, len(x))
	case bool, float64:
		return fmt.Sprintf("um %T", x)
	default:
		return "algo que não conheço"
	}
}

fmt.Println(Descreve(21))
fmt.Println(Descreve("pão"))
fmt.Println(Descreve(2.5))
fmt.Println(Descreve(Descreve))
```

Dentro de cada `case` com um tipo só, `x` já tem aquele tipo: no `case int`, dá para fazer conta com ele. Num `case` com vários tipos, como `bool, float64`, o `x` continua com o tipo da interface, porque o compilador não sabe qual dos dois chegou. E existe um `case nil`, que pega a interface sem nada dentro; sem ele, um `nil` cai no `default`.

```figure type-switch
Qual caso pega cada valor, e que tipo `x` tem lá dentro.
```

Um switch de tipos é a ferramenta certa quando os tipos possíveis são poucos e conhecidos, como ao tratar os valores de um JSON. Quando a lista de `case` cresce a cada tipo novo, é sinal de que o comportamento deveria ser um método de uma interface, e cada tipo deveria cuidar do seu.

## any

Uma interface sem nenhum método, `interface{}`, é satisfeita por qualquer tipo, já que todo tipo tem pelo menos zero métodos. Ela é tão comum que ganhou um nome curto, `any`, que é exatamente o mesmo tipo:

```go
var qualquer any
qualquer = 42
fmt.Printf("%v %T\n", qualquer, qualquer)
qualquer = "agora é texto"
fmt.Printf("%v %T\n", qualquer, qualquer)
```

É assim que o `fmt.Println` aceita valores de qualquer tipo: os parâmetros dele são `any`. O preço é que um `any` não oferece método nenhum. Para fazer qualquer coisa com o valor além de passá-lo adiante, é preciso uma asserção ou um switch de tipos, e a conferência que o compilador faria vira uma conferência na execução. Use `any` quando o tipo realmente pode ser qualquer um, como na impressão; quando a função precisa de algo específico, uma interface com os métodos certos deixa o compilador trabalhar por você.

Dois valores de interface são iguais quando as duas metades são iguais: o mesmo tipo **e** o mesmo valor. O número 1 guardado como `int` é diferente do 1 guardado como `float64`. E há tipos que não têm comparação, como as slices, que vêm mais adiante. Com um deles dentro, o `==` compila, porque o compilador não sabe o que vai chegar, e entra em pânico quando roda:

```go,should_panic
var a, b any = 1, 1.0
fmt.Println(a == b)
a, b = []int{1}, []int{1}
fmt.Println(a == b)
```

## Interface nil

O valor zero de uma interface é `nil`: nenhum tipo e nenhum valor dentro. Comparar com `nil` funciona, mas chamar um método numa interface `nil` derruba o programa, porque não há código para chamar:

```go,should_panic
type Forma interface {
	Area() float64
}

var f Forma
fmt.Println(f == nil)
fmt.Println(f.Area())
```

Há uma armadilha famosa ligada a isso, que depende de ponteiros, assunto de um capítulo próprio. Uma interface só é `nil` quando não tem tipo **nem** valor. Uma interface que guarda um ponteiro `nil` de algum tipo tem um tipo dentro, e por isso não é `nil`:

```go
type Forma interface {
	Area() float64
}

type Quadrado struct {
	Lado float64
}

func (q *Quadrado) Area() float64 { return q.Lado * q.Lado }

var q *Quadrado
var f Forma = q
fmt.Println(q == nil, f == nil)
```

O ponteiro é `nil`, mas a primeira metade da interface tem o tipo `*Quadrado`, como no quarto botão da figura das duas metades, e o `f == nil` dá falso. O caso clássico é uma função que devolve uma interface e, num dos caminhos, devolve um ponteiro `nil` guardado numa variável de tipo concreto: quem chama confere `!= nil`, acha que recebeu algo, e o programa cai logo depois. O capítulo de erros volta a isso, porque `error` é uma interface.

## Boas práticas

Algumas regras de bolso resumem como interfaces costumam ser usadas em Go.

**Aceite interfaces, devolva structs.** Uma função que recebe uma interface aceita qualquer tipo que tenha os métodos de que ela precisa, inclusive tipos que ainda não existem e tipos falsos, escritos só para os testes. Uma função que devolve o tipo concreto dá a quem chama acesso a tudo o que o tipo tem, e não só ao pedaço que a interface mostra.

**A interface fica com quem usa.** Em Java, a interface costuma ser escrita junto da classe que a implementa. Em Go, como a implementação é implícita, a interface fica melhor no pacote que **chama** os métodos, e descreve só o que esse pacote precisa. Um pacote de relatórios que só escreve texto pede um `io.Writer`, e não o tipo de arquivo inteiro.

**Não escreva a interface antes de precisar.** Com um tipo só, uma interface é um nível a mais de leitura sem ganho nenhum. Ela aparece naturalmente quando surge o segundo tipo com o mesmo comportamento, ou quando um teste precisa trocar uma peça.

**Mantenha-as pequenas.** Um ou dois métodos. Se uma função precisa de mais, talvez ela esteja fazendo coisas demais.
