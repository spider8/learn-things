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

O segundo uso mais comum é o **conjunto**: um mapa em que só interessa se a chave está lá. O Go não tem um tipo próprio para isso. Com `map[string]bool`, a pergunta é a própria leitura, porque a chave ausente vale `false`:

```go
pedidos := []string{"café", "bolo", "café", "suco", "bolo", "café"}
visto := map[string]bool{}
for _, p := range pedidos {
	if visto[p] {
		continue
	}
	visto[p] = true
	fmt.Println(p)
}
```

Em código de outros você verá também `map[string]struct{}`, com `visto[p] = struct{}{}` para guardar e `_, ok := visto[p]` para perguntar. A struct vazia ocupa zero bytes, e num conjunto de milhões de chaves isso economiza memória. No resto, o `bool` se lê melhor.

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

O `maps.Keys` não devolve uma slice, e sim um **iterador**: uma função que entrega as chaves uma a uma, formato que o Go 1.23 trouxe e que o `for range` também sabe percorrer. O `slices.Sorted` consome o iterador e devolve uma slice ordenada. O capítulo de iteradores mostra como fazer um.

Dá para mudar o mapa durante o laço, com duas regras. **Apagar** é seguro: um par apagado antes da vez dele não aparece mais. **Criar** é permitido, mas o par novo pode aparecer ou não no resto do laço, e isso muda de uma execução para outra. Não escreva código que dependa da resposta.

```go
estoque := map[string]int{"café": 3, "pão": 0, "bolo": 0}
for produto, quantidade := range estoque {
	if quantidade == 0 {
		delete(estoque, produto)
	}
}
fmt.Println(estoque)
clear(estoque)
fmt.Println(len(estoque))
```

O `clear` esvazia o mapa de uma vez, sem laço.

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

Para uma cópia independente, use `maps.Clone`, que cria outro mapa e copia os pares:

```figure map-shared
Duas variáveis, um mapa. O `maps.Clone` faz o segundo.
```

A cópia tem um nível só. Se os valores são slices ou outros mapas, os dois mapas continuam a dividi-los.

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

O elemento de um mapa pode mudar de lugar quando o mapa cresce, como mostra a última seção, e por isso o Go não deixa mexer num pedaço dele. Tire a struct, altere e grave de volta: `p := estoque["café"]`, `p.Quantidade = 2`, `estoque["café"] = p`.

## Mapas e goroutines

Um mapa não pode ser usado por duas goroutines ao mesmo tempo quando uma delas escreve. Quando o runtime percebe, encerra o programa com `concurrent map writes` ou `concurrent map read and map write`, erros fatais que nem `recover` pega. Mas ele nem sempre percebe, e aí o mapa pode ficar com dados errados em silêncio. O capítulo sobre mutexes mostra como proteger um mapa compartilhado.

## Por dentro de um mapa

Procurar um nome numa lista de um milhão, um a um, leva cerca de 0,3 milissegundo num Mac de 2024. Num mapa do mesmo tamanho, a mesma busca leva 4 nanossegundos: setenta mil vezes menos. O mapa não procura mais depressa. Ele **calcula** onde a chave está.

A conta se chama *hash*: uma função que transforma a chave num número de 64 bits, bem espalhado. A mesma chave dá sempre o mesmo número, e chaves parecidas dão números sem semelhança. Esse número diz em que pedaço da tabela procurar, e o resto nem é olhado.

Desde o Go 1.24, a tabela é feita de **grupos** de 8 casas. Os 57 bits de cima do hash escolhem o grupo. Os 7 de baixo viram uma **etiqueta**, de um byte, guardada junto de cada casa. Para achar uma chave, o Go vai ao grupo, compara a etiqueta com as oito de uma só vez, e só compara a chave inteira onde a etiqueta bate:

```figure map-lookup
Escolha uma chave: o hash leva direto ao grupo, e a etiqueta evita quase toda comparação.
```

Uma etiqueta tem 128 valores possíveis, e por isso duas chaves diferentes têm a mesma 1 vez em 128; a comparação inteira desfaz o engano. Se o grupo está cheio e a chave não está nele, a busca segue para outro grupo. Se há uma casa vazia, ela acaba ali: a chave, se existisse, estaria nessa casa.

Isso só funciona com folga. Quanto mais cheia a tabela, mais buscas passam de um grupo para o outro, e por isso ela cresce antes de encher:

```figure map-growth
Guarde pares até a tabela crescer e siga uma chave mudando de lugar.
```

Os números são os do Go de hoje: até 8 pares cabem num grupo só, e a tabela dobra quando passa de 7/8 das casas. O preço da busca rápida é memória livre, e um trabalho grande de vez em quando. O `make` com um tamanho evita os crescimentos do caminho. Uma tabela de 1024 casas não dobra mais: ela se divide em duas, para que um mapa enorme não precise mudar tudo de lugar numa escrita só.

Quatro regras deste capítulo saem daí:

- A chave tem de ser **comparável**, porque a busca termina com um `==`.
- Não existe `&m["café"]`, e não se muda um campo dentro do mapa: o próximo crescimento levaria o elemento para outro endereço.
- A ordem não quer dizer nada: ela vem do hash, que usa uma semente sorteada para cada mapa, e o começo de cada laço também é sorteado.
- Uma goroutine que escreve pode estar mudando tudo de lugar, e outra que lê naquele instante encontraria a tabela pela metade.
