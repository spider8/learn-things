## if sem parênteses

O `if` de Go dispensa os parênteses em volta da condição e exige as chaves, mesmo quando o corpo tem uma linha só:

```go
temperatura := 31
if temperatura > 30 {
	fmt.Println("calor")
} else if temperatura < 15 {
	fmt.Println("frio")
} else {
	fmt.Println("agradável")
}
```

O `else` fica na mesma linha da chave que fecha o bloco anterior. Não é preferência de estilo: pela regra do ponto e vírgula automático, um `else` no começo da linha seguinte é erro de sintaxe.

As comparações são as de sempre (`==`, `!=`, `<`, `<=`, `>`, `>=`), e os operadores lógicos são `&&` (e), `||` (ou) e `!` (não). O `&&` e o `||` param assim que o resultado está decidido: em `a && b`, se `a` é falso, `b` nem é calculado.

```go
idade := 17
autorizado := true
if idade >= 18 || autorizado {
	fmt.Println("pode entrar")
}
if !(idade >= 18) {
	fmt.Println("menor de idade")
}
```

Essa parada serve para proteger uma conta com outra. Abaixo, a divisão só acontece quando `n` não é zero. Com a ordem trocada, `total/n > 10 && n != 0`, o programa dividiria por zero antes de conferir, e morreria ali:

```go
total, n := 100, 0
if n != 0 && total/n > 10 {
	fmt.Println("média alta")
} else {
	fmt.Println("nada para dividir")
}
```

## Só bool

A condição de um `if` tem de ser um `bool`. Em C, um número diferente de zero conta como verdadeiro; em JavaScript e Python, um texto não vazio também. Em Go, nenhum dos dois:

```go,compile_fail,erro:non-boolean condition in if statement
estoque := 3
if estoque {
	fmt.Println("tem")
}
```

Escreva a comparação que você quer dizer: `if estoque > 0`. Fica um pouco mais longo e muito mais claro. Quem lê não precisa lembrar se zero, texto vazio ou lista vazia contam como falso.

## A instrução inicial

O `if` aceita uma instrução curta antes da condição, separada por ponto e vírgula. É o lugar natural para calcular um valor que só interessa à decisão:

```go
preco := 80
if comDesconto := preco * 9 / 10; comDesconto < 75 {
	fmt.Println("barato:", comDesconto)
} else {
	fmt.Println("ainda caro:", comDesconto)
}
```

A variável criada ali existe dentro do `if` e dos seus `else`, e some quando o `if` termina. Usá-la depois é erro:

```go,compile_fail,erro:undefined: comDesconto
preco := 80
if comDesconto := preco * 9 / 10; comDesconto < 75 {
	fmt.Println("barato")
}
fmt.Println(comDesconto)
```

Isso é uma vantagem: um nome que só serve para uma decisão não fica sobrando no resto da função, onde poderia ser usado por engano. Você vai ver esse formato o tempo todo com erros, no padrão `if err := faz(); err != nil { ... }`.

## Blocos e escopo

A regra vale para qualquer par de chaves: uma variável declarada dentro de um bloco só existe dentro dele. E um bloco interno pode declarar um nome que já existe fora, criando uma variável **nova** que esconde a de fora até o bloco acabar:

```go
total := 10
if total > 5 {
	total := 0 // outra variável, que só existe aqui dentro
	total++
	fmt.Println("dentro:", total)
}
fmt.Println("fora:", total)
```

Esse sombreamento com `:=` é uma armadilha clássica: a intenção era mudar o `total` de fora, e o `:=` criou outro. Dentro de um bloco, quando o objetivo é alterar uma variável que já existe, use `=`.

```figure shadowing-scopes
Um caractere decide qual `total` muda. Compare `:=` e `=`.
```

O compilador não avisa, porque as duas formas são válidas, e o `go vet` também não. A pista costuma ser um valor que muda dentro do bloco e volta ao que era depois dele.

## switch

O `switch` compara um valor com uma série de casos e executa o primeiro que bate. Em Go, ao contrário de C e Java, **só** o caso escolhido roda: não é preciso `break` no fim de cada um, e um caso pode listar vários valores separados por vírgula:

```go
dia := "sábado"
switch dia {
case "sábado", "domingo":
	fmt.Println("fim de semana")
case "sexta":
	fmt.Println("quase lá")
default:
	fmt.Println("dia útil")
}
```

O `default` roda quando nenhum caso bate, e pode ficar de fora. Repetir o mesmo valor em dois casos é erro de compilação, `duplicate case`: o segundo nunca rodaria.

Sem nenhum valor depois da palavra `switch`, cada `case` é uma condição completa, e o primeiro verdadeiro vence. É o jeito limpo de escrever uma cadeia de `if`/`else if`:

```go
nota := 82
switch {
case nota >= 90:
	fmt.Println("A")
case nota >= 75:
	fmt.Println("B")
case nota >= 60:
	fmt.Println("C")
default:
	fmt.Println("D")
}
```

A ordem dos casos importa: com 82, o primeiro caso verdadeiro é `nota >= 75`. Se ele viesse antes do `nota >= 90`, um 95 também cairia no B. Depois que um caso vence, os de baixo nem são calculados, o que importa quando um `case` chama uma função.

```figure switch-walk
Mova o valor e troque a ordem dos casos: o primeiro verdadeiro vence.
```

Quando você quer mesmo continuar no caso seguinte, existe a palavra `fallthrough`, que pula para o corpo do próximo caso **sem testar** a condição dele. É raro, e quase sempre um caso com vários valores resolve melhor.

```go
n := 1
switch n {
case 1:
	fmt.Println("um")
	fallthrough
case 2:
	fmt.Println("dois, ou caiu aqui")
case 3:
	fmt.Println("três")
}
```

## Sair cedo

Um estilo que você vai ver em quase todo código Go é tratar os casos especiais primeiro, cada um com um `return`, e deixar o caminho principal no fim, sem recuo. Compare:

```go,ignore
// Com ifs aninhados, o caminho principal fica enterrado.
func Frete(peso int, cidade string) int {
	if peso > 0 {
		if cidade == "Recife" {
			return 10
		} else {
			return 25
		}
	} else {
		return 0
	}
}

// Saindo cedo, cada caso especial é uma linha e o fim é o caso comum.
func Frete(peso int, cidade string) int {
	if peso <= 0 {
		return 0
	}
	if cidade == "Recife" {
		return 10
	}
	return 25
}
```

As duas fazem o mesmo, mas a segunda se lê de cima para baixo, como uma lista de regras. Quando um `if` termina com `return`, o `else` depois dele é desnecessário, e linters como o `revive` (e os revisores) pedem para tirá-lo.
