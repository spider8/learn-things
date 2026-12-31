## Uma linguagem pequena de propósito

Go nasceu no Google, entre 2007 e 2009, das mãos de Robert Griesemer, Rob Pike e Ken Thompson. O incômodo que os moveu era prático: programas grandes em C++ levavam muitos minutos para compilar, e o código de equipes grandes ficava difícil de ler porque cada pessoa usava um pedaço diferente de uma linguagem enorme.

A resposta foi uma linguagem com poucas peças. A especificação inteira cabe numa tarde de leitura, há uma única palavra para os laços (`for`) e uma única formatação aceita para o código. Em troca dessa contenção, Go entrega:

- **Compilação rápida.** Projetos inteiros compilam em segundos, e o compilador é rápido o bastante para você rodá-lo a cada pequena mudança.
- **Um executável só.** O resultado da compilação é um arquivo que roda sozinho, sem máquina virtual nem bibliotecas para instalar junto.
- **Memória gerenciada.** Um coletor de lixo libera o que ninguém mais usa, sem `free` e sem regras de posse para aprender antes de escrever a primeira linha.
- **Concorrência na própria linguagem.** Goroutines e canais, que você vai ver nos capítulos finais, fazem parte da sintaxe, e não de uma biblioteca.

Go é usado sobretudo em servidores, ferramentas de linha de comando e infraestrutura: Docker, Kubernetes e o próprio compilador de Go são escritos em Go.

## Um programa inteiro

Este é um programa completo, do jeito que fica num arquivo `main.go`:

```go
package main

import "fmt"

func main() {
	fmt.Println("Olá, Gopher!")
}
```

Cada linha tem um papel:

- `package main` diz que o arquivo faz parte do pacote `main`. Todo arquivo Go começa declarando seu pacote, e `main` é o nome especial do pacote que vira um executável.
- `import "fmt"` traz o pacote `fmt` (de *format*), da biblioteca padrão, que sabe escrever na tela.
- `func main()` é a função por onde o programa começa. Quando ela termina, o programa termina.
- `fmt.Println` chama a função `Println` do pacote `fmt`. O nome começa com maiúscula porque em Go só o que começa com maiúscula pode ser usado de fora do pacote.

Nos capítulos, a maioria dos exemplos mostra só o miolo do programa, para não repetir sempre as mesmas três linhas. O botão de rodar completa o resto: põe o `package main`, os `import` dos pacotes que aparecem no código e, quando falta, a `func main` em volta. Este exemplo roda como o de cima:

```go
fmt.Println("Olá de novo")
fmt.Println(40 + 2)
```

## Do texto ao executável

Go é uma linguagem **compilada**: antes de rodar, o código inteiro é lido, conferido e traduzido para instruções da máquina. Em linguagens interpretadas, como Python, quem executa o seu código é outro programa, o interpretador, que faz esse trabalho enquanto tudo já está rodando.

```text
$ go build -o hello .    # compila a pasta atual num executável chamado hello
$ ./hello
Olá, Gopher!

$ go run .               # compila num lugar temporário e roda em seguida
Olá, Gopher!
```

O `go build` trabalha em quatro etapas. Primeiro lê o texto e confere a **sintaxe**: as chaves, os parênteses, a forma de cada comando. Depois confere os **nomes e os tipos**: se cada nome existe e é usado, e se os valores combinam. Só então gera o **código de máquina**, um pacote de cada vez. Por fim, a **ligação** junta o seu código, o dos pacotes que ele usa e o do próprio Go num arquivo só.

```figure build-pipeline
Escolha um programa e veja em que etapa ele para, ou o que vai dentro do executável.
```

Compilar antes tem duas consequências que você vai sentir o tempo todo. A primeira é velocidade: o programa compilado roda sem ninguém no meio do caminho, e costuma ser bem mais rápido que o mesmo programa numa linguagem interpretada. A segunda é que muitos erros aparecem **antes** de o programa rodar. Uma função chamada com o tipo errado de argumento nunca chega a executar: o compilador recusa o programa e diz onde está o problema.

E a compilação é rápida porque a linguagem ajuda. Um `import` sem uso é erro, e dois pacotes não podem importar um ao outro. Assim, cada pacote é compilado uma vez só, depois dos que ele importa, e o resultado fica num cache, para não refazer o que não mudou. Num Mac com chip da Apple, compilar o "Olá" do zero, com os 57 pacotes da biblioteca padrão que ele acaba usando, levou 2,4 segundos. Com o cache, 0,07.

O executável carrega junto um pequeno *runtime*, o código do Go que cuida do coletor de lixo e das goroutines. É por isso que um "olá mundo" em Go ocupa uns 2 MB, mas também é por isso que ele roda em qualquer Mac da mesma arquitetura sem instalar nada.

## Um compilador exigente

Em Go, algumas coisas que outras linguagens só avisam são **erros**. Uma variável declarada dentro de uma função e nunca usada impede a compilação:

```go,compile_fail,erro:declared and not used
total := 10
```

Um `import` que o arquivo não usa também:

```go,compile_fail,erro:imported and not used
package main

import (
	"fmt"
	"os"
)

func main() {
	fmt.Println("só uso o fmt")
}
```

Parece rigidez demais quando você está experimentando, e no começo incomoda. O motivo é que uma variável esquecida quase sempre é um erro de verdade (um cálculo feito e nunca aproveitado, ou um nome digitado errado em outro lugar), e um `import` sobrando deixa a compilação mais lenta à toa. Quando você quer mesmo descartar um valor, atribua ao identificador em branco, `_`, que existe para isso:

```go
total := 10
_ = total
```

As mensagens do compilador seguem sempre o mesmo formato: arquivo, linha, coluna e o problema.

```text
./main.go:4:2: declared and not used: total
```

Leia a mensagem inteira, devagar. Neste app, os erros mais comuns aparecem com uma explicação em português logo abaixo, mas a mensagem original continua lá, porque é ela que você vai encontrar fora daqui.

## Comentários

Um comentário de uma linha começa com `//`. Um comentário de bloco fica entre `/*` e `*/`, mas na prática quase todo código Go usa só `//`:

```go
// Esta linha não faz nada no programa.
fmt.Println("mas esta sim") // e um comentário pode vir no fim da linha
/* um bloco
   de várias linhas */
```

O comentário logo acima de uma função, começando pelo nome dela, é o seu **comentário de documentação**. Ferramentas como o `go doc` e o site pkg.go.dev mostram esse texto como a documentação da função:

```go,ignore
// Double devolve o dobro de n.
func Double(n int) int {
	return n * 2
}
```

## Uma formatação só

Todo código Go do mundo tem a mesma cara, porque existe uma ferramenta, o `gofmt`, que decide a formatação: recuo com tabulação, chave de abertura na mesma linha, espaços em volta dos operadores conforme a precedência. Não há discussão sobre estilo, e você lê o código de qualquer projeto como se fosse seu.

A chave na mesma linha não é só estilo. Em Go, como em C, os comandos terminam em ponto e vírgula, mas quem os escreve é o compilador. No fim de uma linha, ele põe um `;` se o último símbolo dela for um nome, um número, um texto, uma das palavras `break`, `continue`, `fallthrough` e `return`, ou um destes sinais: `++`, `--`, `)`, `]` e `}`. A linha `func main()` termina em `)`. Com a chave embaixo, a função acaba antes de começar:

```go,compile_fail,erro:syntax error
package main

import "fmt"

func main()
{
	fmt.Println("chave na linha errada")
}
```

A mesma regra explica outros dois tropeços que voltam nos próximos capítulos: o `else` tem de ficar na linha da chave que fecha, e uma lista escrita em várias linhas precisa de vírgula também depois do último item.

```figure semicolon-insertion
Onde o Go põe os pontos e vírgulas que você não escreve.
```

Ao lado do `gofmt` existe o `go vet`, que procura erros que compilam mas quase certamente estão errados, como um `Printf` com o número errado de argumentos. Neste app, o `go vet` roda junto com cada programa, e o que ele encontra aparece como aviso.

## Como funcionam os exercícios

Cada exercício é um arquivo Go com uma tarefa: fazer compilar, implementar uma função, refatorar sem usar certa palavra, ou prever o que um programa faz antes de rodá-lo. Quando você clica em Testar, o curso roda `go test` com testes escritos para aquele exercício. Um teste é uma função que começa com `Test`:

```go,ignore
// Dois vira quatro
func TestTwo(t *testing.T) {
	check(t, "Double(2)", Double(2), 4)
}
```

O `check` é uma pequena função de apoio deste app: compara o valor que sua função devolveu com o esperado e, se forem diferentes, mostra os dois lado a lado no painel de testes. O capítulo sobre pacotes volta aos testes com calma; por enquanto, basta saber ler um.
