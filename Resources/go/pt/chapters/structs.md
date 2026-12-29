## Agrupar campos

Até aqui, cada variável guardava uma coisa só: um número, um texto, um `bool`. Uma **struct** junta várias delas num tipo novo, com um nome para cada parte. Um livro tem título, autor e número de páginas, e passar os três sempre juntos, como três parâmetros soltos, logo fica confuso. Com uma struct, o livro vira um valor só:

```go
type Livro struct {
	Titulo  string
	Autor   string
	Paginas int
}

l := Livro{Titulo: "Vidas Secas", Autor: "Graciliano Ramos", Paginas: 176}
fmt.Println(l.Titulo, "tem", l.Paginas, "páginas")
l.Paginas = 180
fmt.Println(l)
```

A declaração `type Livro struct { ... }` cria o tipo, e cada linha dentro dela é um **campo**, com nome e tipo. O valor é criado com um **literal**, o nome do tipo seguido dos campos entre chaves, e cada campo é lido ou alterado com um ponto: `l.Titulo`.

A regra da maiúscula do primeiro capítulo vale também para os campos: `Titulo` pode ser usado de fora do pacote, e um campo chamado `titulo` só de dentro. Os exemplos deste capítulo usam maiúsculas porque é o que você vai ver na maior parte dos tipos de bibliotecas.

No código dos outros, é comum haver um texto entre crases depois do tipo de um campo. É uma **tag**:

```go
type Livro struct {
	Titulo  string `json:"titulo"`
	Paginas int    `json:"paginas"`
}

fmt.Println(Livro{Titulo: "Vidas Secas", Paginas: 176})
```

O compilador guarda a tag junto do campo e não faz nada com ela. Quem a lê, com o programa rodando, são pacotes como o `encoding/json`, que usa aquele nome no arquivo no lugar de `Titulo`. O capítulo sobre ler e escrever mostra o uso.

## Literais e valor zero

Num literal com os nomes dos campos, a ordem não importa, e os campos que ficam de fora recebem o valor zero do seu tipo. Uma variável declarada sem valor é uma struct com todos os campos no valor zero:

```go
type Livro struct {
	Titulo  string
	Autor   string
	Paginas int
}

rascunho := Livro{Titulo: "Sem nome"}
var vazio Livro
fmt.Printf("%+v\n", rascunho)
fmt.Printf("%+v\n", vazio)
```

O verbo `%+v` mostra os nomes dos campos junto com os valores, e é o jeito mais rápido de inspecionar uma struct. O `%v`, que o `Println` usa, mostra só os valores, na ordem da declaração.

Também é possível escrever o literal sem os nomes, com os valores na ordem dos campos: `Livro{"Vidas Secas", "Graciliano Ramos", 176}`. Funciona, mas é frágil. Se alguém acrescentar um campo à struct, todos esses literais param de compilar, e se trocar dois campos do mesmo tipo de lugar, eles continuam compilando com os valores trocados. Para tipos de outros pacotes, o `go vet` reclama dessa forma. Prefira sempre os nomes.

## Structs dentro de structs

O tipo de um campo pode ser outra struct. Um pedido tem um endereço de entrega, e o endereço tem rua, número e cidade:

```go
type Endereco struct {
	Rua    string
	Numero int
	Cidade string
}

type Pedido struct {
	Codigo  int
	Entrega Endereco
}

p := Pedido{
	Codigo:  4021,
	Entrega: Endereco{Rua: "Rua da Aurora", Numero: 52, Cidade: "Recife"},
}
fmt.Println(p.Entrega.Cidade)
p.Entrega.Numero = 54
fmt.Printf("%+v\n", p)
```

O acesso encadeia os pontos: `p.Entrega.Cidade`. Repare também na vírgula depois do último campo do literal, antes da chave que fecha: num literal escrito em várias linhas ela é obrigatória, pela mesma regra do ponto e vírgula automático que obriga a chave do `if` a ficar na mesma linha.

## Structs anônimas

Quando um agrupamento só é usado num lugar, a struct não precisa de nome. Uma **struct anônima** é declarada e preenchida de uma vez:

```go
ponto := struct {
	X, Y int
}{X: 3, Y: 4}
fmt.Println(ponto.X*ponto.X + ponto.Y*ponto.Y)
```

Como nos parâmetros das funções, campos seguidos do mesmo tipo podem dividir o tipo, como em `X, Y int`. Structs anônimas aparecem bastante em testes, para montar uma lista de casos, e para ler um JSON de formato que só interessa a uma função. Fora desses casos, um tipo com nome costuma deixar o código mais claro, e pode ganhar métodos, coisa que uma struct anônima não pode.

## Embutir uma struct

Um campo pode ser declarado só com o tipo, sem nome. Esse é um campo **embutido**, e os campos dele passam a ser acessíveis direto pela struct de fora, como se fossem dela. Diz-se que eles são **promovidos**:

```go
type Pessoa struct {
	Nome  string
	Email string
}

type Funcionario struct {
	Pessoa
	Setor string
}

f := Funcionario{
	Pessoa: Pessoa{Nome: "Ana", Email: "ana@exemplo.com"},
	Setor:  "Financeiro",
}
fmt.Println(f.Nome, f.Setor)
fmt.Println(f.Pessoa.Email)
```

O campo embutido tem como nome o nome do tipo: `f.Pessoa` é a struct inteira, e `f.Nome` é um atalho para `f.Pessoa.Nome`. Se a struct de fora tiver um campo com o mesmo nome de um campo promovido, o de fora vence, e o de dentro continua acessível pelo caminho completo.

```figure method-promotion
Onde o Go procura cada nome: primeiro na struct de fora, depois nas embutidas.
```

No literal, até o Go 1.26, o campo embutido precisava ser preenchido pelo nome do tipo, como no exemplo acima. O Go 1.27 passou a aceitar os campos promovidos direto no literal, mas só em módulos que declaram essa versão. Os exercícios deste app declaram `go 1.25`, e aqui o compilador ainda recusa:

```go,compile_fail,erro:promoted field
type Pessoa struct {
	Nome string
}

type Funcionario struct {
	Pessoa
	Setor string
}

f := Funcionario{Nome: "Ana", Setor: "Financeiro"}
fmt.Println(f.Nome)
```

Embutir parece herança, mas não é. Um `Funcionario` **tem** uma `Pessoa` dentro; ele não **é** uma `Pessoa`. Uma função que pede uma `Pessoa` não aceita um `Funcionario`, e é preciso passar a parte certa, `f.Pessoa`:

```go,compile_fail,erro:cannot use f
type Pessoa struct {
	Nome string
}

type Funcionario struct {
	Pessoa
	Setor string
}

func Cumprimenta(p Pessoa) string {
	return "Olá, " + p.Nome
}

f := Funcionario{Pessoa: Pessoa{Nome: "Ana"}, Setor: "Financeiro"}
fmt.Println(Cumprimenta(f))
```

O que permite tratar tipos diferentes do mesmo jeito, em Go, são as interfaces, assunto do próximo capítulo.

## Métodos

Um **método** é uma função ligada a um tipo. Ele é declarado como uma função comum, com um parâmetro a mais, o **receptor**, entre parênteses antes do nome:

```go
type Retangulo struct {
	Largura, Altura int
}

func (r Retangulo) Area() int {
	return r.Largura * r.Altura
}

func (r Retangulo) Quadrado() bool {
	return r.Largura == r.Altura
}

sala := Retangulo{Largura: 4, Altura: 5}
fmt.Println(sala.Area(), sala.Quadrado())
```

A chamada usa o ponto, `sala.Area()`, e dentro do método o receptor `r` é o valor em que ele foi chamado. O nome do receptor costuma ser curto, uma ou duas letras tiradas do tipo, e o mesmo em todos os métodos do tipo.

O receptor `r Retangulo` é um receptor **por valor**: como qualquer parâmetro, ele é uma cópia. Um método assim pode ler os campos à vontade, mas o que ele muda fica na cópia:

```go
type Produto struct {
	Nome  string
	Preco int
}

func (p Produto) Reajusta(aumento int) {
	p.Preco += aumento
	fmt.Println("dentro do método:", p.Preco)
}

cafe := Produto{Nome: "café", Preco: 5}
cafe.Reajusta(10)
fmt.Println("depois:", cafe.Preco)
```

No meio da chamada, há duas structs na memória, cada uma no seu quadro da pilha, o de quem chamou em cima e o do método embaixo:

```figure receiver-copy
O método trabalha numa cópia, que some quando ele termina.
```

Para um método mudar a struct original, o receptor precisa ser um **ponteiro**, escrito com um asterisco antes do tipo. O capítulo de ponteiros explica o que acontece por baixo; por enquanto, basta reconhecer a forma:

```go
type Contador struct {
	Total int
}

func (c *Contador) Soma() {
	c.Total++
}

var visitas Contador
visitas.Soma()
visitas.Soma()
fmt.Println(visitas.Total)
```

Métodos não são exclusividade das structs: qualquer tipo declarado no pacote pode ter métodos, inclusive um tipo feito a partir de um número, como `type Celsius float64`. E os métodos de uma struct embutida são promovidos junto com os campos: se `Pessoa` tiver um método `Assinatura`, `f.Assinatura()` funciona num `Funcionario`.

## Comparar structs

Duas structs do mesmo tipo podem ser comparadas com `==` e `!=`, e são iguais quando todos os campos são iguais, um a um:

```go
type Ponto struct {
	X, Y int
}

a := Ponto{X: 1, Y: 2}
b := Ponto{X: 1, Y: 2}
c := Ponto{X: 2, Y: 1}
fmt.Println(a == b, a == c)
```

Isso só funciona quando todos os campos podem ser comparados. Números, textos, `bool` e outras structs comparáveis podem; funções, slices e mapas, não. Uma struct com um campo desses não aceita `==`, e o compilador avisa antes:

```go,compile_fail,erro:cannot be compared
type Botao struct {
	Rotulo   string
	AoClicar func()
}

a := Botao{Rotulo: "Salvar"}
b := Botao{Rotulo: "Salvar"}
fmt.Println(a == b)
```

Um campo de interface, assunto do próximo capítulo, escapa dessa conferência, porque o compilador não sabe o que vai estar lá dentro. O `==` compila, e, se os dois lados guardarem ali um valor sem comparação, o programa entra em pânico ao chegar à linha.

## Structs na memória

Os campos de uma struct ficam lado a lado na memória, na ordem em que foram declarados. Mas não necessariamente colados: o processador lê mais rápido um número de 8 bytes que começa num endereço múltiplo de 8, e o compilador insere bytes vazios, o **preenchimento**, para deixar cada campo alinhado. Por isso a ordem dos campos muda o tamanho da struct:

```go
type Espalhada struct {
	Ativo   bool
	Saldo   int64
	Pausado bool
}

type Compacta struct {
	Saldo   int64
	Ativo   bool
	Pausado bool
}

fmt.Println(unsafe.Sizeof(Espalhada{}), unsafe.Sizeof(Compacta{}))
```

Os mesmos três campos ocupam 24 bytes numa ordem e 16 na outra. Na primeira, o `Ativo` sozinho deixa 7 bytes vazios antes do `Saldo`, e o `Pausado` deixa mais 7 no fim, porque o tamanho da struct inteira também é arredondado para um múltiplo de 8: assim, numa lista de structs, a próxima também começa alinhada. Na segunda, os dois `bool` dividem a mesma sobra.

A regra vale para qualquer tipo. Um número ou um `bool` começa num múltiplo do próprio tamanho: 4 para um `int32`, 1 para um `bool`, que cabe em qualquer lugar. E a struct inteira segue o mais exigente dos seus campos. Se o maior deles é um `int32`, tudo gira em torno de 4, e não de 8. Aqui está a mesma struct com um campo a mais, um `Nivel` de 4 bytes:

```figure struct-padding
Mude a ordem dos campos e veja onde o Go põe bytes vazios.
```

O `unsafe.Sizeof` é calculado pelo compilador e só serve para olhar. Na prática, a regra é escrever os campos na ordem que deixa o código mais claro e só reorganizá-los, do maior para o menor, quando milhões de cópias da struct vão para a memória e a medição mostra que vale a pena.

## A struct vazia

Uma struct sem nenhum campo, `struct{}`, é um tipo válido, e o valor dela, `struct{}{}`, ocupa zero bytes:

```go
type Sinal struct{}

fmt.Println(unsafe.Sizeof(Sinal{}), unsafe.Sizeof(struct{}{}))
```

Parece inútil, mas ela aparece sempre que só a presença de algo importa, e não um valor. Um mapa de `string` para `struct{}` funciona como um conjunto de textos sem gastar memória com os valores, e um canal de `struct{}` manda avisos sem carregar dados. Os dois usos voltam nos capítulos de mapas e de canais. Um tipo sem campos também pode ter métodos, e é um jeito comum de agrupar comportamento que não precisa guardar nada.
