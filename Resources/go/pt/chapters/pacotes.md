## Pacote é uma pasta

Todo arquivo Go começa dizendo a que pacote pertence, e todos os arquivos de uma mesma pasta pertencem ao mesmo pacote. Um pacote é a unidade de organização do código: dentro dele, tudo enxerga tudo; de fora, só o que ele **exporta**.

```text
loja/
├── go.mod
├── main.go            package main
├── estoque/
│   ├── estoque.go     package estoque
│   └── reserva.go     package estoque
└── preco/
    └── preco.go       package preco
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

Para usar um pacote de outro módulo, o `go get` baixa e anota a versão no `go.mod`, e o `go.sum` guarda o hash de cada módulo baixado, para ninguém trocar o código por baixo:

```text
$ go get github.com/google/uuid@v1.6.0
go: added github.com/google/uuid v1.6.0

$ go mod tidy        # tira o que não é mais usado e acrescenta o que falta
```

As versões seguem o versionamento semântico (`v1.6.0`: grande, média, pequena), e uma versão grande nova (`v2`) muda o caminho de import (`.../uuid/v2`), para as duas poderem conviver. Neste app, os programas rodam sem internet e só com a biblioteca padrão, que já é grande o bastante para quase tudo que um curso precisa.

## internal

Um pacote dentro de uma pasta chamada `internal` só pode ser importado pelo código que está na pasta mãe de `internal` ou abaixo dela. É o jeito de dividir um módulo em vários pacotes sem que os de dentro virem parte da sua interface pública:

```text
loja/
├── internal/
│   └── banco/         só loja/... pode importar
└── preco/             qualquer um pode importar
```

## Ordem de inicialização

Antes da `main`, cada pacote inicializa suas variáveis de nível de pacote e depois roda suas funções `init`, na ordem em que aparecem. A exceção é uma variável que usa outra declarada mais abaixo: ela espera pela outra. Os pacotes importados inicializam antes de quem os importa:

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

O `t.Errorf` marca o teste como falho e continua; o `t.Fatalf` marca e para ali. Para vários casos da mesma função, o padrão de Go é a **tabela**: uma slice de structs com entrada e resultado esperado, percorrida num laço:

```go,ignore
func TestComDesconto(t *testing.T) {
	casos := []struct {
		valor, percentual, quero int
	}{
		{200, 10, 180},
		{99, 50, 49},
		{0, 30, 0},
	}
	for _, c := range casos {
		if got := ComDesconto(c.valor, c.percentual); got != c.quero {
			t.Errorf("ComDesconto(%d, %d) = %d, quero %d",
				c.valor, c.percentual, got, c.quero)
		}
	}
}
```

Acrescentar um caso é acrescentar uma linha. Os testes dos exercícios deste app usam a função `confira` no lugar do `if` com `t.Errorf` e, em geral, uma função por situação em vez de uma tabela, para cada uma aparecer com o seu título na lista.

```text
$ go test ./...              # todos os pacotes do módulo
$ go test -run Desconto -v   # só os testes com Desconto no nome, mostrando cada um
```

## Documentação

O comentário logo acima de um nome exportado, começando pelo próprio nome, é a documentação dele. O `go doc` mostra no terminal, e o site pkg.go.dev mostra para todos os módulos públicos:

```text
$ go doc strings.Fields
func Fields(s string) []string
    Fields splits the string s around each instance of one or more consecutive
    white space characters...
```

Ler a documentação da biblioteca padrão é um hábito que paga rápido: os pacotes `strings`, `strconv`, `slices`, `maps`, `time` e `errors` já resolvem boa parte do que você escreveria à mão.
