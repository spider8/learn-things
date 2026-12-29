## Erro é um valor

Go não tem exceções. Uma função que pode falhar devolve, além do resultado, um valor do tipo `error`, quase sempre como último retorno. Quem chama confere esse valor logo em seguida:

```go
idade, err := strconv.Atoi("42")
if err != nil {
	fmt.Println("não é um número:", err)
	return
}
fmt.Println("daqui a um ano:", idade+1)
```

Quando dá certo, `err` é `nil` e o resultado vale. Quando dá errado, `err` diz o que aconteceu e o resultado não deve ser usado: quase sempre é o valor zero do tipo, mas nada garante isso. O próprio `Atoi` devolve zero para um texto que não é número, e o maior `int` para um número que não cabe:

```go
n, err := strconv.Atoi("4x2")
fmt.Println(n)
fmt.Println(err)
n, err = strconv.Atoi("99999999999999999999")
fmt.Println(n)
fmt.Println(err)
```

O `if err != nil` repetido é a marca registrada do código Go, e no começo parece verboso. A vantagem é que todo ponto onde algo pode falhar fica visível na leitura: não há um `throw` escondido três chamadas abaixo que pula metade da função. E como o erro é um valor comum, dá para guardá-lo, compará-lo, embrulhá-lo e passá-lo adiante como qualquer outro.

## A interface error

O tipo `error` é uma interface da própria linguagem, com um método só:

```go,ignore
type error interface {
	Error() string
}
```

Qualquer tipo com um método `Error() string` é um erro. O `fmt.Println` chama esse método para mostrar o erro, e por isso imprimir um `err` mostra a mensagem.

A forma mais simples de criar um erro é com o pacote `errors`, ou com `fmt.Errorf`, que monta a mensagem como o `Sprintf`:

```go
func Dividir(a, b int) (int, error) {
	if b == 0 {
		return 0, errors.New("divisão por zero")
	}
	return a / b, nil
}

fmt.Println(Dividir(10, 2))
_, err := Dividir(1, 0)
fmt.Println(err)
falha := fmt.Errorf("a vaga %d não existe", 7)
fmt.Println(falha)
```

Por convenção, a mensagem de um erro começa com letra minúscula e não termina com ponto: ela costuma aparecer no meio de outra frase, como `abrindo o arquivo: permissão negada`.

## Não ignore o erro sem querer

Descartar um erro com `_` compila, mas esconde a falha. Aqui sobra o zero do tipo, e o programa segue como se nada tivesse acontecido:

```go
quantidade, _ := strconv.Atoi("três")
fmt.Println("comprando", quantidade, "itens")
```

O compilador não obriga você a tratar o erro. Ele só ajuda quando você usa o resultado: para guardar o número, é preciso receber os dois valores, e escrever `_` é uma decisão explícita, que fica no código para quem revisar. Use só quando a falha é mesmo impossível ou irrelevante, e de preferência com um comentário dizendo por quê.

Já uma chamada sozinha numa linha joga fora tudo o que a função devolve, inclusive o erro, sem nenhum aviso:

```go
os.Remove("arquivo-que-nao-existe.txt")
fmt.Println("removido?")

if err := os.Remove("arquivo-que-nao-existe.txt"); err != nil {
	fmt.Println(err)
}
```

O `go vet` também não reclama. Muitos projetos usam o `errcheck`, uma ferramenta à parte que aponta essas linhas.

## Tipos de erro próprios

Quando quem chama precisa saber mais que a mensagem, crie um tipo. Uma struct com um método `Error` guarda os detalhes da falha:

```go
type ErroDeSaldo struct {
	Saldo  int
	Pedido int
}

func (e ErroDeSaldo) Error() string {
	return fmt.Sprintf("saldo insuficiente: tem %d, pediu %d",
		e.Saldo, e.Pedido)
}

func Sacar(saldo, valor int) (int, error) {
	if valor > saldo {
		return saldo, ErroDeSaldo{Saldo: saldo, Pedido: valor}
	}
	return saldo - valor, nil
}

_, err := Sacar(50, 80)
fmt.Println(err)
```

A função devolve `error`, e não `ErroDeSaldo`: quem chama trata todos os erros do mesmo jeito, e quem precisa dos detalhes pode pedir por eles, como mostra a seção de `errors.As` adiante.

## Embrulhar com %w

Um erro que sobe por várias funções ganha contexto em cada uma. O verbo `%w` do `fmt.Errorf` embrulha o erro original dentro do novo, sem perder o de dentro:

```go
func LerIdade(texto string) (int, error) {
	n, err := strconv.Atoi(texto)
	if err != nil {
		return 0, fmt.Errorf("lendo a idade: %w", err)
	}
	return n, nil
}

_, err := LerIdade("4x2")
fmt.Println(err)
```

A mensagem final lê como uma trilha, do mais geral ao mais específico. É o padrão do código Go: cada camada diz o que estava tentando fazer, e a causa original fica no fim.

Com `%v` no lugar de `%w`, a mensagem sai igual, mas o erro de dentro vira só texto. A diferença aparece na próxima seção.

Embrulhar também é uma promessa. Com `%w`, quem chama pode perguntar pelo erro de dentro e passa a depender dele: no dia em que você trocar a biblioteca que o gerava, o código dessa pessoa quebra. Quando o erro de dentro é um detalhe seu, que pode mudar, use `%v`, e só a mensagem sai.

E trate cada erro uma vez só. Ou a função o registra num log e resolve a situação, ou o devolve com contexto para quem chamou. Registrar **e** devolver faz a mesma falha aparecer uma vez por camada no log, como se fossem várias.

## errors.Is e errors.As

Alguns erros são valores fixos, exportados por um pacote para serem comparados: `io.EOF`, `strconv.ErrSyntax`, `os.ErrNotExist`. São os **erros sentinela**. Para perguntar se um erro é um deles, mesmo embrulhado, use `errors.Is`, que desembrulha camada por camada:

```go
_, err := strconv.Atoi("4x2")
embrulhado := fmt.Errorf("lendo a idade: %w", err)
comoTexto := fmt.Errorf("lendo a idade: %v", err)
fmt.Println(errors.Is(embrulhado, strconv.ErrSyntax))
fmt.Println(errors.Is(comoTexto, strconv.ErrSyntax))
```

O `%v` perdeu a ligação com o erro original: a mensagem é a mesma, mas o `errors.Is` não acha mais nada lá dentro. Por baixo, embrulhar é guardar um erro num campo do outro, e procurar é seguir esses campos até achar ou até acabar:

```figure error-chain
`errors.Is` desce camada por camada. Troque um `%w` por `%v` e a corrente se rompe.
```

Para um tipo de erro, como o `ErroDeSaldo`, a pergunta é outra: "este erro é desse tipo? Se for, me dê os detalhes". Isso é o `errors.As`, que recebe o endereço de uma variável do tipo procurado (o `&` é assunto do capítulo de ponteiros) e a preenche:

```go
type ErroDeSaldo struct{ Saldo, Pedido int }

func (e ErroDeSaldo) Error() string { return "saldo insuficiente" }

err := fmt.Errorf("pagando a conta: %w", ErroDeSaldo{Saldo: 50, Pedido: 80})
var saldo ErroDeSaldo
if errors.As(err, &saldo) {
	fmt.Println("faltam", saldo.Pedido-saldo.Saldo)
}
```

O tipo da variável precisa ser exatamente o que a função devolveu. Um erro devolvido como `&ErroDeSaldo{...}` tem o tipo `*ErroDeSaldo`, e procurar por `ErroDeSaldo` não o encontra.

Comparar com `==` só funciona com o erro exato, sem embrulho. Prefira `errors.Is` e `errors.As` sempre que o erro puder ter passado por outras funções.

Um erro também pode embrulhar vários. O `errors.Join` junta os que receber, descarta os `nil` e devolve `nil` se não sobrar nenhum; o `fmt.Errorf` aceita mais de um `%w` na mesma mensagem. O `errors.Is` e o `errors.As` procuram em todos. Serve para conferir um formulário inteiro e devolver todas as falhas de uma vez:

```go
package main

import (
	"errors"
	"fmt"
)

var ErrNome = errors.New("falta o nome")
var ErrIdade = errors.New("a idade é negativa")

func Conferir(nome string, idade int) error {
	var erroNome, erroIdade error
	if nome == "" {
		erroNome = ErrNome
	}
	if idade < 0 {
		erroIdade = ErrIdade
	}
	return errors.Join(erroNome, erroIdade)
}

func main() {
	err := Conferir("", -1)
	fmt.Println(err)
	fmt.Println(errors.Is(err, ErrIdade), Conferir("Ana", 30) == nil)
}
```

O Go 1.26 trouxe uma forma mais curta, `errors.AsType`, que dispensa a variável declarada antes: `if saldo, ok := errors.AsType[ErroDeSaldo](err); ok { ... }`. O tipo entre colchetes é um parâmetro de tipo, assunto do capítulo de genéricos. Os módulos deste app declaram `go 1.25`: aqui ela até roda, se o Go instalado for o 1.26 ou mais novo, mas o `go vet` avisa que `errors.AsType` pede um módulo que declare `go 1.26`.

## Um erro nil que não é nil

O capítulo de interfaces avisou de uma armadilha: uma interface que guarda um ponteiro `nil` não é `nil`. Como `error` é uma interface, é com erros que ela mais aparece. Basta a função guardar o erro numa variável do tipo concreto e devolvê-la no fim:

```go
type ErroDeCampo struct{ Campo string }

func (e *ErroDeCampo) Error() string { return "campo vazio: " + e.Campo }

func Validar(nome string) error {
	var falha *ErroDeCampo
	if nome == "" {
		falha = &ErroDeCampo{Campo: "nome"}
	}
	return falha
}

err := Validar("Ana")
fmt.Println(err == nil)
```

O nome não está vazio, e `falha` continua sendo um ponteiro `nil`. Mas o `return falha` o guarda numa interface `error`, que passa a carregar o tipo `*ErroDeCampo`, e quem chama vê um erro onde não houve nenhum. A saída é nunca passar pelo tipo concreto: declare a variável como `error` ou, mais simples, devolva `nil` escrito por extenso no caminho em que deu certo, e `&ErroDeCampo{...}` direto no `return` do caminho que falhou.

## Pânico

Algumas falhas não são erros esperados, e sim defeitos do programa: um índice fora do limite, uma divisão inteira por zero, um ponteiro `nil` usado. Nesses casos o Go entra em **pânico**: para a função atual, roda os `defer` pendentes dela, faz o mesmo com cada função que a chamou e, se ninguém interromper, encerra o programa com a mensagem e a linha onde aconteceu.

```go,should_panic
func Media(soma, quantidade int) int {
	return soma / quantidade
}

fmt.Println(Media(30, 3))
fmt.Println(Media(0, 0))
```

Você também pode chamar `panic` diretamente. A regra prática é: `panic` é para o que não deveria acontecer nunca, uma situação que indica um bug. Entrada inválida do usuário, arquivo que não existe e servidor fora do ar são situações normais, e viram `error`.

```go,should_panic
func Mes(numero int) string {
	if numero < 1 || numero > 12 {
		panic(fmt.Sprintf("mês %d não existe", numero))
	}
	return "ok"
}

fmt.Println(Mes(3))
fmt.Println(Mes(13))
```

## recover

Um `defer` pode interromper um pânico com `recover`, que devolve o valor passado ao `panic`. O `recover` só tem efeito chamado diretamente pela função adiada, e a execução não volta ao ponto do pânico: a função que tem o `defer` termina ali, e quem a chamou continua normalmente.

```go
func Seguro(f func()) (problema string) {
	defer func() {
		if r := recover(); r != nil {
			problema = fmt.Sprint(r)
		}
	}()
	f()
	return ""
}

fmt.Printf("%q\n", Seguro(func() { fmt.Println("tudo certo") }))
fmt.Printf("%q\n", Seguro(func() { panic("deu ruim") }))
```

O `Seguro` funciona porque o resultado tem nome. Como o capítulo de funções mostrou, os adiados rodam antes de a função voltar, e o `defer` ainda consegue escrever em `problema`; no caso do pânico, o `return ""` do fim nem chega a rodar.

```figure panic-unwind
O pânico desce a pilha rodando os adiados, até alguém recuperar ou o programa acabar.
```

Nem tudo dá para segurar. O `recover` só enxerga o pânico da própria goroutine, a linha de execução em que ele roda, assunto do capítulo de canais. E ele não vale para os erros fatais do runtime, como a pilha que estourou ou o programa em que todos esperam para sempre: esses encerram o processo na hora, sem rodar nenhum adiado.

Isso existe para fronteiras: um servidor web usa `recover` para que o pânico de uma requisição não derrube as outras. No código do dia a dia, quase nunca é a ferramenta certa. Se a falha é esperada, devolva um `error`.
