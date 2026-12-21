## Chave e valor

Um mapa associa chaves a valores: o tipo `map[string]int` guarda números indexados por texto. Um literal lista os pares, e o acesso é com colchetes, como numa slice:

```go
idades := map[string]int{
	"Ana":   31,
	"Bruno": 27,
}
idades["Carla"] = 45
fmt.Println(idades["Ana"], len(idades))
```

Atribuir a uma chave que já existe troca o valor; a uma chave nova, cria o par. O `delete` remove uma chave, e não reclama se ela não existir:

```go
estoque := map[string]int{"café": 3, "pão": 10}
estoque["café"] = 2
delete(estoque, "pão")
delete(estoque, "bolo")
fmt.Println(estoque)
```

O `fmt` imprime os mapas com as chaves em ordem, para a saída ser previsível. O mapa em si não tem ordem nenhuma, como mostra a seção sobre percorrer.

## A chave que não existe

Ler uma chave que não está no mapa não é erro nem pânico: devolve o valor zero do tipo do valor. Isso é cômodo para contar, mas não distingue "a chave vale zero" de "a chave não existe". Para isso há a segunda forma da leitura, que devolve também um `bool`:

```go
notas := map[string]int{"Ana": 0}
fmt.Println(notas["Ana"], notas["Bruno"])

nota, ok := notas["Bruno"]
fmt.Println(nota, ok)
if _, ok := notas["Ana"]; ok {
	fmt.Println("a Ana fez a prova")
}
```

O nome `ok` é convenção, e o formato `if v, ok := m[k]; ok` aparece o tempo todo em código Go.

## Contar com um mapa

Como a chave ausente vale zero, contar ocorrências fica em uma linha: `m[k]++` funciona mesmo na primeira vez que `k` aparece.

```go
texto := "o rato roeu a roupa do rei de roma"
contagem := map[rune]int{}
for _, letra := range texto {
	if letra != ' ' {
		contagem[letra]++
	}
}
fmt.Println(contagem['r'], contagem['o'], contagem['z'])
```

## make e o mapa nil

Um mapa também nasce com `make`, que aceita um tamanho inicial como dica para evitar realocações:

```go
precos := make(map[string]float64, 100)
precos["café"] = 4.5
fmt.Println(precos)
```

O valor zero de um mapa é `nil`. Um mapa `nil` pode ser lido (tudo vale zero) e percorrido (não há nada), mas **escrever** nele é um pânico:

```go,should_panic
var cadastro map[string]int
fmt.Println(cadastro["Ana"], len(cadastro))
cadastro["Ana"] = 31
```

Diferente do `append`, que cria o array quando a slice é `nil`, um mapa precisa existir antes da primeira escrita. Crie com `make` ou com um literal vazio, `map[string]int{}`.

## Percorrer não tem ordem

O `for range` sobre um mapa entrega chave e valor, numa ordem que o Go sorteia de propósito a cada laço, para ninguém depender dela:

```go
capitais := map[string]string{
	"PE": "Recife", "BA": "Salvador", "CE": "Fortaleza",
}
for uf, cidade := range capitais {
	fmt.Println(uf, cidade)
}
```

Rode o exemplo algumas vezes: a ordem muda.

Quando a ordem importa (para mostrar na tela, para um teste), pegue as chaves, ordene e percorra a lista ordenada. Os pacotes `maps` e `slices` fazem isso em uma linha:

```go
capitais := map[string]string{
	"PE": "Recife", "BA": "Salvador", "CE": "Fortaleza",
}
for _, uf := range slices.Sorted(maps.Keys(capitais)) {
	fmt.Println(uf, capitais[uf])
}
```

O `maps.Keys` não devolve uma slice, e sim um **iterador**: uma função que entrega as chaves uma a uma, formato que o Go 1.23 trouxe e que o `for range` também sabe percorrer. O `slices.Sorted` consome o iterador e devolve uma slice ordenada.

## Mapas são referências

Um mapa é, por dentro, um ponteiro para uma estrutura no heap. Atribuir um mapa a outra variável ou passá-lo para uma função não copia os pares: as duas variáveis veem o mesmo mapa.

```go
func Zerar(m map[string]int) {
	for k := range m {
		m[k] = 0
	}
}

pontos := map[string]int{"Ana": 10, "Bruno": 7}
copia := pontos
copia["Carla"] = 3
Zerar(pontos)
fmt.Println(pontos)
```

Para uma cópia independente, use `maps.Clone`.

## Que tipos podem ser chave

A chave tem de ser de um tipo **comparável** com `==`: números, textos, `bool`, ponteiros, canais, arrays e structs feitas só desses tipos. Uma interface também serve, mas guardar nela um valor que não se compara, como uma slice, é um pânico. Slices, mapas e funções não são comparáveis e não podem ser chave:

```go,compile_fail,erro:invalid map key type
visitas := map[[]string]int{}
fmt.Println(visitas)
```

Uma struct como chave resolve o caso de chave composta, sem precisar juntar textos:

```go
type Posicao struct{ Linha, Coluna int }

tabuleiro := map[Posicao]string{}
tabuleiro[Posicao{0, 0}] = "X"
tabuleiro[Posicao{1, 2}] = "O"
fmt.Println(tabuleiro[Posicao{1, 2}], len(tabuleiro))
```

## Mapas de mapas e de slices

O valor de um mapa pode ser qualquer coisa, inclusive outro mapa ou uma slice. Com mapas aninhados, lembre que o mapa de dentro também começa `nil` e precisa ser criado antes da primeira escrita:

```go
turmas := map[string][]string{}
turmas["manhã"] = append(turmas["manhã"], "Ana")
turmas["manhã"] = append(turmas["manhã"], "Bruno")
turmas["tarde"] = append(turmas["tarde"], "Carla")
fmt.Println(turmas)

vendas := map[string]map[string]int{}
if vendas["Recife"] == nil {
	vendas["Recife"] = map[string]int{}
}
vendas["Recife"]["café"] += 3
fmt.Println(vendas)
```

O `append` numa slice `nil` funciona, e por isso o mapa de slices não precisa de cuidado especial. O mapa de mapas precisa do `if`.

Com structs, há outro cuidado. Ler um campo direto do mapa funciona, mas mudar só esse campo não compila:

```go,compile_fail,erro:cannot assign to struct field
type Produto struct{ Preco, Quantidade int }

estoque := map[string]Produto{"café": {Preco: 12, Quantidade: 3}}
estoque["café"].Quantidade = 2
```

O elemento de um mapa pode mudar de lugar quando o mapa cresce, e por isso o Go não deixa mexer num pedaço dele. Tire a struct, altere e grave de volta: `p := estoque["café"]`, `p.Quantidade = 2`, `estoque["café"] = p`.

## Mapas e goroutines

Um mapa não pode ser usado por duas goroutines ao mesmo tempo quando uma delas escreve. Quando o runtime percebe, encerra o programa com `concurrent map writes` ou `concurrent map read and map write`, erros fatais que nem `recover` pega. Mas ele nem sempre percebe, e aí o mapa pode ficar com dados errados em silêncio. O capítulo sobre mutexes mostra como proteger um mapa compartilhado.
