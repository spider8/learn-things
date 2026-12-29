## Pacote é uma pasta

Todo arquivo Go começa dizendo a que pacote pertence, e todos os arquivos de uma mesma pasta pertencem ao mesmo pacote. Um pacote é a unidade de organização do código: dentro dele, tudo enxerga tudo; de fora, só o que ele **exporta**.

```pastas
loja/
  go.mod
  main.go        package main
  estoque/
    estoque.go   package estoque
    reserva.go   package estoque
  preco/
    preco.go     package preco
```

O pacote `main` é especial: é o único que vira executável, e precisa ter uma `func main`. Os outros são bibliotecas, importadas por quem precisa delas. Os dois arquivos de `estoque/` são um pacote só: uma função declarada em `reserva.go` pode ser chamada de `estoque.go` sem import nenhum.

## Maiúscula exporta

Não há palavras `public` ou `private`. Um nome que começa com letra maiúscula é exportado, visível de fora do pacote; com minúscula, só existe dentro dele. A regra vale para funções, tipos, variáveis, constantes, campos de struct e métodos:

```go,ignore
package preco

// Exportada: outros pacotes chamam preco.ComDesconto.
func ComDesconto(valor, percentual int) int {
	return valor - arredondar(valor*percentual, 100)
}

// Só o pacote preco usa.
func arredondar(a, b int) int {
	return (a + b/2) / b
}
```

Com a biblioteca padrão é igual. Tentar usar um nome que o pacote não exporta é erro de compilação, e o compilador às vezes até sugere o certo:

```go,compile_fail,erro:undefined: strings.toUpper
fmt.Println(strings.toUpper("go"))
```

Um campo com minúscula numa struct exportada também fica escondido, e esse é o jeito de Go de proteger um dado: o pacote oferece métodos que mantêm as regras, e ninguém de fora mexe no campo direto.

```go,compile_fail,erro:cannot refer to unexported field
var b strings.Builder
b.WriteString("olá")
fmt.Println(b.buf)
```

## Módulos e o go.mod

Um **módulo** é um conjunto de pacotes que são versionados e distribuídos juntos. Ele é definido por um arquivo `go.mod` na raiz, criado com `go mod init`:

```text
$ go mod init github.com/ana/loja
go: creating new go.mod: module github.com/ana/loja

$ cat go.mod
module github.com/ana/loja

go 1.25
```

O nome do módulo é o começo do caminho de import de todos os seus pacotes. O `main.go` da loja importa o pacote da pasta `estoque/` como `github.com/ana/loja/estoque`, e usa o nome declarado no `package`, que por convenção é o último pedaço do caminho:

```go,ignore
package main

import (
	"fmt"

	"github.com/ana/loja/estoque"
)

func main() {
	fmt.Println(estoque.Disponivel("café"))
}
```

A linha `go 1.25` diz a versão mínima da linguagem que o módulo usa. O `go mod init` escreve o número de acordo com o Go instalado, e na sua máquina ele pode ser outro. Os exercícios deste app são um módulo chamado `exercicio`, com `go 1.25`.

## Dependências

Para usar um pacote de outro módulo, o `go get` o baixa e anota a versão no `go.mod`. O `go.sum` guarda o hash de cada módulo baixado, para ninguém trocar o código por baixo:

```text
$ go get rsc.io/quote@v1.5.2
go: added golang.org/x/text v0.0.0-20170915032832-14c0d48ead0c
go: added rsc.io/quote v1.5.2
go: added rsc.io/sampler v1.3.0

$ go mod tidy        # tira o que não é mais usado e acrescenta o que falta
```

Você pediu um módulo e vieram três, porque o `quote` usa o `sampler`, que usa o `text`. Repare na versão do `sampler`: existem mais novas que a v1.3.0, e nenhuma delas entrou. O `go.mod` do `quote` pede a v1.3.0, e no Go esse pedido quer dizer "no **mínimo** esta".

Quando dois módulos pedem versões diferentes de um terceiro, entra a **maior das pedidas**. Ela atende aos dois, porque cada um só exigiu um mínimo. Uma versão que ninguém pediu nunca entra, por mais nova que seja:

```figure version-selection
Cada módulo pede um mínimo, e o Go usa o maior dos mínimos.
```

A consequência é um build que se repete. Outros gerenciadores escolhem a versão mais nova que serve, e o resultado muda no dia em que alguém publica uma. Aqui, o mesmo `go.mod` dá as mesmas versões hoje e no ano que vem, e só muda quando você manda, com `go get`.

A regra se apoia no versionamento semântico (`v1.5.2`: grande, média, pequena), em que uma versão média ou pequena não quebra quem usava a anterior. Uma mudança que quebra pede um número grande novo, e a partir do 2 ele entra no caminho do import: `rsc.io/quote/v3` é outro módulo para o Go, e pode conviver com `rsc.io/quote` no mesmo programa.

Neste app, os programas rodam sem internet e só com a biblioteca padrão, que já é grande o bastante para quase tudo que um curso precisa.

## internal

Um pacote dentro de uma pasta chamada `internal` só pode ser importado pelo código que está na pasta mãe de `internal` ou abaixo dela. É o jeito de dividir um módulo em vários pacotes sem que os de dentro virem parte da sua interface pública:

```pastas
loja/
  internal/
    banco/    só loja/... pode importar
  preco/      qualquer um pode importar
```

## Ordem de inicialização

Muita coisa acontece antes da primeira linha da `main`. Cada pacote calcula as suas variáveis de nível de pacote e depois roda as suas funções `init`, na ordem em que aparecem:

```go
var versao = carregar()

func carregar() string {
	fmt.Println("1. variáveis do pacote")
	return "1.0"
}

func init() {
	fmt.Println("2. init")
}

func main() {
	fmt.Println("3. main, versão", versao)
}
```

Com vários pacotes, vale uma regra só: um pacote só começa quando todos os que ele importa terminaram, com o `init` e tudo. Assim, o código que usa `preco.Taxa` nunca a encontra pela metade. Dentro de um pacote, a ordem é a do arquivo, com uma exceção: a variável que usa outra declarada mais abaixo espera por ela.

```figure init-order
Dos importados para a `main`: variáveis primeiro, depois o `init` de cada pacote.
```

A mesma regra explica por que dois pacotes **não podem se importar um ao outro**. Se `loja` importa `preco` e `preco` importa `loja`, cada um teria de ficar pronto antes do outro, e o compilador recusa com `import cycle not allowed`. Isso vale também para uma volta mais comprida, que passe por cinco pacotes.

O ciclo costuma aparecer quando os dois precisam do mesmo tipo. O remédio mais comum é mover esse tipo para um terceiro pacote, que os dois importam e que não importa nenhum deles. O outro é um dos lados declarar uma interface com os métodos de que precisa, em vez de importar o tipo concreto.

O `init` não pode ser chamado por ninguém e não recebe nem devolve nada. Ele é útil para preparar uma tabela ou registrar algo, mas esconde trabalho que acontece só por importar um pacote. Use pouco.

## Testes

Os testes de um pacote ficam em arquivos terminados em `_test.go`, na mesma pasta, e só são compilados pelo `go test`. Cada função `TestXxx(t *testing.T)` é um teste:

```go,ignore
package preco

import "testing"

func TestComDesconto(t *testing.T) {
	got := ComDesconto(200, 10)
	if got != 180 {
		t.Errorf("ComDesconto(200, 10) = %d, quero 180", got)
	}
}
```

O `t.Errorf` marca o teste como falho e continua; o `t.Fatalf` marca e para ali. Para vários casos da mesma função, o padrão de Go é a **tabela**: uma slice de structs com a entrada e o resultado esperado, percorrida num laço. O `t.Run` faz de cada linha um teste com nome próprio:

```go,ignore
func TestComDesconto(t *testing.T) {
	casos := []struct {
		nome                     string
		valor, percentual, quero int
	}{
		{"conta exata", 200, 10, 180},
		{"metade de centavo", 99, 50, 49},
		{"valor zero", 0, 30, 0},
	}
	for _, c := range casos {
		t.Run(c.nome, func(t *testing.T) {
			if got := ComDesconto(c.valor, c.percentual); got != c.quero {
				t.Errorf("ComDesconto(%d, %d) = %d, quero %d",
					c.valor, c.percentual, got, c.quero)
			}
		})
	}
}
```

Acrescentar um caso é acrescentar uma linha. Suponha que alguém troque o arredondamento de `ComDesconto` por uma divisão simples. O `go test` diz qual linha da tabela percebeu, e as outras rodam mesmo assim:

```text
$ go test ./...
--- FAIL: TestComDesconto (0.00s)
    --- FAIL: TestComDesconto/metade_de_centavo (0.00s)
        preco_test.go:17: ComDesconto(99, 50) = 50, quero 49
FAIL

$ go test -run Desconto -v              # só os testes com Desconto no nome, um por um
$ go test -run 'Desconto/metade' ./...  # uma linha só da tabela
```

Ao consertar um defeito, comece pelo teste: escreva o caso que o mostra, **veja falhar**, e só então mexa no código. Um teste que nunca falhou pode estar conferindo a coisa errada.

O `go test -cover` diz que parte do código os testes fizeram rodar. Serve para achar o que ninguém testa, e não para provar que está certo. Só com o caso `200, 10`, a cobertura de `ComDesconto` já é de 100%, com o arredondamento certo ou com o errado: os dois dão 180. O que pega defeito são os casos de **fronteira**, como o zero, o vazio, o último que cabe e o primeiro que não cabe.

O mesmo comando mede velocidade. Um **benchmark** é uma função `BenchmarkXxx`, e o `b.Loop()`, que existe desde o Go 1.24, repete o corpo até o tempo medido ficar estável:

```go,ignore
func BenchmarkComMais(b *testing.B) {
	for b.Loop() {
		ComMais(partes) // junta 100 pedaços com s += p
	}
}
```

```text
$ go test -bench=. -benchmem
BenchmarkComMais-12      186232    9662 ns/op    42216 B/op    99 allocs/op
BenchmarkComJoin-12     1855626     662.7 ns/op    896 B/op     1 allocs/op
```

Depois do nome vêm quantas vezes o corpo rodou e, por vez, os nanossegundos, os bytes pedidos ao heap e o número de alocações. O `strings.Join` calcula o tamanho antes e aloca uma vez só. O `+=` cria um texto novo a cada pedaço, e por isso perde de catorze a um. O tempo muda de uma máquina para outra; o número de alocações quase nunca, e é por ele que vale começar a olhar.

Os testes dos exercícios deste app usam a função `confira` no lugar do `if` com `t.Errorf` e, em geral, uma função por situação em vez de uma tabela, para cada uma aparecer com o seu título na lista.

## Documentação

O comentário logo acima de um nome exportado, começando pelo próprio nome, é a documentação dele. O `go doc` mostra no terminal, e o site pkg.go.dev mostra para todos os módulos públicos:

```text
$ go doc strings.Fields
package strings // import "strings"

func Fields(s string) []string
    Fields splits the string s around each instance of one or more consecutive
    white space characters...
```

Ler a documentação da biblioteca padrão é um hábito que paga rápido: os pacotes `strings`, `strconv`, `slices`, `maps`, `time` e `errors` já resolvem boa parte do que você escreveria à mão.
