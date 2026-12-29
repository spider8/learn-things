## Declarar uma função

Uma função começa com `func`, seguido do nome, dos parâmetros entre parênteses e do tipo do resultado. Como nas variáveis, o tipo vem **depois** do nome, tanto nos parâmetros quanto no resultado:

```go
func Area(largura int, altura int) int {
	return largura * altura
}

fmt.Println(Area(3, 4))
```

Quando parâmetros seguidos têm o mesmo tipo, o tipo pode ser escrito uma vez só, no último: `func Area(largura, altura int) int` é a mesma função. Uma função que não devolve nada simplesmente não declara resultado:

```go
func Aviso(nome string, vagas int) {
	fmt.Printf("%s: restam %d vagas\n", nome, vagas)
}

Aviso("Oficina de Go", 3)
```

A chamada precisa passar exatamente os argumentos que a função declara, nem mais nem menos. Go não tem parâmetro opcional nem valor padrão: o que a assinatura diz é o que a chamada escreve. (Funções como o `fmt.Println`, que aceitam qualquer quantidade, são declaradas de um jeito especial, que o capítulo de slices mostra.)

```go,compile_fail,erro:not enough arguments in call to Area
func Area(largura, altura int) int {
	return largura * altura
}

fmt.Println(Area(3))
```

As funções declaradas no nível do pacote podem ser chamadas antes do ponto do arquivo em que aparecem. A ordem das declarações num arquivo Go não importa; só a ordem dos comandos dentro de uma função.

## Mais de um resultado

Uma função pode devolver vários valores. Os tipos dos resultados vão entre parênteses, e o `return` lista os valores na mesma ordem:

```go
func Divide(a, b int) (int, int) {
	return a / b, a % b
}

quociente, resto := Divide(17, 5)
fmt.Println(quociente, resto)
```

Quem chama recebe todos os valores de uma vez, com uma variável para cada. Receber só um é erro, porque o compilador não sabe qual dos dois você queria:

```go,compile_fail,erro:assignment mismatch
func Divide(a, b int) (int, int) {
	return a / b, a % b
}

quociente := Divide(17, 5)
fmt.Println(quociente)
```

Para ficar com um e descartar o outro, use o identificador em branco, `_`, no lugar da variável que não interessa. Ele recebe o valor e o joga fora, e o compilador não reclama de variável sem uso:

```go
func Divide(a, b int) (int, int) {
	return a / b, a % b
}

_, resto := Divide(17, 5)
fmt.Println("sobram", resto)
```

Esse formato é a base de dois padrões que você vai ver em todo código Go: devolver um valor junto com um `bool` que diz se deu certo, e devolver um valor junto com um `error`. O segundo tem um capítulo próprio.

## Resultados com nome

Os resultados também podem ter nome. Nesse caso eles funcionam como variáveis locais, que já começam com o valor zero do seu tipo, e um `return` sem nada depois devolve o valor que elas têm naquele momento:

```go
func Relogio(segundos int) (horas, minutos int) {
	horas = segundos / 3600
	minutos = segundos % 3600 / 60
	return
}

fmt.Println(Relogio(7530))
```

O ganho maior é na assinatura: `(horas, minutos int)` documenta qual número é qual, e `(int, int)` não diz nada. O `return` sem valores, o "return nu", é outra história. Numa função de cinco linhas ele é inofensivo, mas numa função comprida quem lê precisa voltar ao topo e procurar o que cada nome vale naquele ponto. A recomendação comum é dar nomes aos resultados quando eles ajudam a entender a assinatura e, mesmo assim, escrever os valores no `return`: `return horas, minutos`.

Os resultados com nome também convivem mal com o sombreamento do capítulo de condicionais. Um `:=` dentro de um bloco cria uma variável nova com o mesmo nome, e o compilador recusa um return nu que devolveria o resultado escondido:

```go,compile_fail,erro:result parameter total not in scope at return
func Soma(a, b int) (total int) {
	if a > 0 {
		total := a + b
		fmt.Println("parcial", total)
		return
	}
	return
}

fmt.Println(Soma(1, 2))
```

## Sair cedo

Sair cedo, como no capítulo de condicionais, combina com vários resultados: o caso especial devolve tudo o que a função promete e sai. O padrão mais comum entrega o valor junto com um `bool` que diz se ele serve:

```go
func Parcela(total, vezes int) (int, bool) {
	if vezes <= 0 {
		return 0, false
	}
	return total / vezes, true
}

if valor, ok := Parcela(300, 4); ok {
	fmt.Println("parcelas de", valor)
}
_, ok := Parcela(300, 0)
fmt.Println("em zero vezes:", ok)
```

O nome `ok` para o `bool` que diz se deu certo é uma convenção, e vale segui-la: quem lê `valor, ok :=` já sabe o que esperar. E repare como a instrução inicial do `if` cabe bem aqui: `valor` só existe onde ele faz sentido.

## A função recebe uma cópia

Em Go, todo argumento é passado **por valor**: a função recebe uma cópia do que foi passado, numa variável própria. Mudar o parâmetro dentro da função não muda a variável de quem chamou:

```go
func Zera(n int) {
	n = 0
	fmt.Println("dentro:", n)
}

x := 7
Zera(x)
fmt.Println("fora:", x)
```

Cada chamada ganha seu próprio espaço na pilha, com os seus parâmetros e variáveis locais. No meio da chamada, há dois números separados na memória:

```memoria
--- dentro de Zera, depois de `n = 0`
main
  x: 7
Zera
  n: 0
```

Quando `Zera` termina, o espaço dela some, e o `x` de `main` nunca foi tocado. Para a função mudar um valor de quem chama, o caminho mais simples é devolver o valor novo e deixar quem chamou atribuir: `x = Dobro(x)`. O outro caminho é passar o endereço da variável, um ponteiro, que tem um capítulo próprio.

Essa regra vale para todos os tipos, inclusive os maiores, como as structs, que têm um capítulo próprio. Ela é o motivo de uma função em Go nunca trocar por surpresa o valor de uma variável sua: sem o endereço dela, a função só tem uma cópia. Fique atento a dois tipos que vêm adiante, as slices e os mapas. A cópia deles é pequena e aponta para os mesmos dados, e por isso a função consegue mudar os elementos que você enxerga.

## Uma função que chama a si mesma

Uma função pode chamar a si mesma, e isso se chama **recursão**. Ela serve para problemas que contêm uma versão menor deles próprios: o fatorial de 4 é 4 vezes o fatorial de 3, uma pasta tem outras pastas dentro, um comentário tem respostas que também são comentários. Toda função recursiva tem duas partes: o **caso base**, que responde sem se chamar, e o passo, que se chama com um problema menor.

```go
func Fatorial(n int) int {
	if n <= 1 {
		return 1
	}
	return n * Fatorial(n-1)
}

fmt.Println(Fatorial(4), Fatorial(10))
```

Não existe um `n` só. Cada chamada ganha o seu espaço na pilha, com a sua cópia do parâmetro, e fica parada na multiplicação até a chamada seguinte devolver um número. Em `Fatorial(4)` chegam a existir quatro `n` ao mesmo tempo, e nenhuma conta é feita antes de o caso base responder:

```figure call-stack
Cada chamada tem o seu `n` e espera a de cima. A pilha cresce para cima: avance e veja os resultados descerem.
```

O custo está nesses espaços: a memória cresce com a profundidade, enquanto um laço que faz a mesma conta usa um `n` só. A pilha do Go começa com poucos kilobytes e cresce quando precisa, por isso um milhão de chamadas encaixadas funciona. O teto é 1 GB. Sem caso base, ou com um passo que não diminui o problema, a função chega lá em poucos segundos, e o programa morre com `goroutine stack exceeds 1000000000-byte limit` e `fatal error: stack overflow`. Nada no programa consegue segurar essa queda.

Por isso, em Go, o laço costuma ser a primeira escolha quando os dados são uma fila, um item depois do outro. A recursão ganha quando eles têm a forma de uma árvore, como as pastas dentro de pastas: ali o laço precisaria de uma pilha feita à mão, e a das chamadas já está pronta.

## Funções são valores

Uma função é um valor como um número ou um texto: pode ir para uma variável, ser passada como argumento e ser devolvida por outra função. O tipo de uma função é escrito com os tipos dos parâmetros e do resultado, sem os nomes: `func(int) int` é "função que recebe um `int` e devolve um `int`".

```go
func Dobro(n int) int { return n * 2 }

func Quadrado(n int) int { return n * n }

func Aplica(f func(int) int, n int) int {
	return f(n)
}

fmt.Println(Aplica(Dobro, 5), Aplica(Quadrado, 5))
transforma := Quadrado
fmt.Printf("%T %d\n", transforma, transforma(9))
```

Repare que `Aplica(Dobro, 5)` passa `Dobro` sem parênteses: é a função em si, e não o resultado de chamá-la. Passar uma função é o jeito de deixar quem chama decidir um pedaço do comportamento, como o critério de uma ordenação ou o que fazer com cada item de uma lista.

O valor zero de uma variável de tipo função é `nil`, uma função que não existe. Chamar uma função `nil` derruba o programa:

```go,should_panic
var calcula func(int) int
fmt.Println(calcula == nil)
fmt.Println(calcula(3))
```

## Funções anônimas

Uma função não precisa de nome. Uma **função anônima** é escrita direto no lugar em que é usada, com `func`, os parâmetros e o corpo:

```go
# func Aplica(f func(int) int, n int) int {
# 	return f(n)
# }
#
cubo := func(n int) int {
	return n * n * n
}
fmt.Println(cubo(3))
fmt.Println(Aplica(func(n int) int { return n + 100 }, 5))
```

É o formato comum quando a função é pequena e só faz sentido naquele ponto: dar nome a `func(n int) int { return n + 100 }` e declará-la longe dali só espalharia o código. Uma função anônima também pode ser chamada no próprio lugar em que é escrita, com os argumentos logo depois da chave de fechamento:

```go
area := func(largura, altura int) int {
	return largura * altura
}(3, 4)
fmt.Println(area)
```

## defer

Um `defer` antes de uma chamada adia essa chamada para o momento em que a função em volta termina, seja por um `return`, seja chegando ao fim do corpo, seja por um pânico, assunto do capítulo de erros:

```go
func Tarefa() {
	fmt.Println("abre")
	defer fmt.Println("fecha")
	fmt.Println("trabalha")
}

Tarefa()
```

O uso clássico é a limpeza: logo depois de abrir um arquivo, escreve-se `defer arquivo.Close()`, e o arquivo é fechado em qualquer saída da função, inclusive nas saídas cedo. O par abre e fecha fica junto no código, em vez de o fechamento se repetir antes de cada `return`.

Duas regras explicam todo o comportamento do `defer`. A primeira: com vários `defer`, eles rodam na ordem **inversa** em que foram escritos, como uma pilha de pratos, em que o último posto é o primeiro tirado. A segunda: os argumentos da chamada adiada são calculados **na hora** do `defer`, e não no fim.

```go
func Pilha() {
	nivel := 1
	defer fmt.Println("defer A vê nivel =", nivel)
	nivel = 2
	defer fmt.Println("defer B vê nivel =", nivel)
	nivel = 3
	defer func() {
		fmt.Println("a função anônima vê nivel =", nivel)
	}()
	fmt.Println("fim do corpo")
}

Pilha()
```

Os dois primeiros `defer` guardaram o valor de `nivel` no momento em que foram escritos, 1 e 2. A função anônima não recebe argumento nenhum: ela lê a variável `nivel` quando roda, e no fim ela vale 3.

```figure defer-stack
Os adiados empilham com os argumentos já calculados e saem do último para o primeiro.
```

Falta dizer quando, exatamente, eles rodam. Um `return 21` acontece em três tempos: primeiro o 21 é gravado no resultado da função, depois rodam os adiados, e só então a função volta para quem chamou. Se o resultado tem nome, um adiado consegue mudá-lo nesse intervalo. Se não tem, o `return` já copiou o valor, e o que o adiado muda é só uma variável que vai sumir:

```go
func ComNome() (r int) {
	defer func() { r *= 2 }()
	return 21
}

func SemNome() int {
	r := 21
	defer func() { r *= 2 }()
	return r
}

fmt.Println(ComNome(), SemNome())
```

A primeira devolve 42, e a segunda, 21. O capítulo de erros usa esse intervalo para transformar um pânico em erro.

Em dois lugares o `defer` engana. O `os.Exit` encerra o programa na hora, sem rodar nenhum adiado, e o `log.Fatal` chama o `os.Exit` por dentro: a limpeza que dependia do `defer` não acontece. E o `defer` espera o fim da **função**, não do bloco: num laço que abre mil arquivos com `defer arquivo.Close()`, os mil ficam abertos até a função acabar. O conserto é pôr o corpo do laço numa função própria, que fecha o seu arquivo a cada volta.

## Closures

Uma função anônima enxerga as variáveis do lugar em que foi escrita, e continua enxergando depois que esse lugar termina. A função junto com as variáveis que ela guarda se chama **closure**. O exemplo clássico é um contador:

```go
func Contador() func() int {
	n := 0
	return func() int {
		n++
		return n
	}
}

proximo := Contador()
fmt.Println(proximo(), proximo(), proximo())
outro := Contador()
fmt.Println(outro(), proximo())
```

`Contador` já terminou quando `proximo()` é chamada, e mesmo assim o `n` continua existindo e mudando de uma chamada para a outra. Cada chamada a `Contador` cria um `n` novo, e por isso `outro` começa do zero sem mexer no de `proximo`.

Como esse `n` precisa sobreviver ao fim de `Contador`, o compilador não o guarda na pilha, que é desfeita quando a função termina, e sim no heap, a área de memória que o coletor de lixo administra. A variável `proximo` guarda o endereço de um par, o código da função e o endereço de `n`; o desenho encurta o caminho e liga as duas direto. Aqui a `main` fica no alto e a chamada mais nova entra embaixo dela, ao contrário da pilha do `Fatorial`:

```figure closure-variable
O `n` continua vivo depois que `Contador` termina, porque a closure aponta para ele.
```

O `n` só é liberado quando nenhuma closure aponta mais para ele. Você não precisa pedir nada disso: o compilador decide sozinho o que vai para o heap, e o comando `go build -gcflags=-m` mostra essas decisões para quem tiver curiosidade.

## Funções que devolvem funções

Uma função que devolve outra função é uma fábrica: recebe uma configuração e devolve uma função pronta para usar com ela.

```go
func Multiplicador(fator int) func(int) int {
	return func(n int) int {
		return n * fator
	}
}

triplo := Multiplicador(3)
fmt.Println(triplo(5), triplo(10))
fmt.Println(Multiplicador(10)(7))
```

`Multiplicador(10)(7)` chama a fábrica e, em seguida, a função que ela devolveu. Transformar uma função de dois parâmetros, `func(fator, n int) int`, numa cadeia de funções de um parâmetro cada é o que se chama **currying**. Ele é útil quando um dos argumentos é decidido muito antes do outro:

```go
func Desconto(percentual int) func(preco int) int {
	return func(preco int) int {
		return preco - preco*percentual/100
	}
}

blackFriday := Desconto(30)
fmt.Println(blackFriday(200), blackFriday(90))
```

A regra de desconto é montada uma vez, num lugar, e quem aplica não precisa saber o percentual: só recebe uma `func(int) int`. Note o nome `preco` no tipo do resultado, `func(preco int) int`. Ele é opcional e não muda o tipo, mas diz para quem lê o que entra na função devolvida.

## Escopo de bloco

O capítulo de condicionais mostrou que um nome declarado entre chaves só existe até a chave que fecha. Acima das funções há mais um nível, o **pacote**: o que é declarado fora de qualquer função é visto por todas elas, e vive enquanto o programa roda.

```go
package main

import "fmt"

var chamadas int

func Registra() {
	chamadas++
}

func main() {
	Registra()
	Registra()
	fmt.Println("chamadas:", chamadas)
}
```

Variáveis do pacote são práticas e perigosas na mesma medida: qualquer função pode mudá-las, e quem lê uma função não sabe o que ela altera sem ler o corpo inteiro. Prefira passar o que a função precisa por parâmetro e receber o resultado no retorno; quando uma função precisa lembrar de algo entre chamadas, uma closure, como o contador acima, guarda o estado sem expô-lo ao pacote todo.
