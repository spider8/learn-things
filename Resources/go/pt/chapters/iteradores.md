## Entregar um valor de cada vez

Você quer percorrer os números primos até um milhão, ou as linhas de um arquivo enorme, e talvez parar no meio. Uma função que devolve uma slice precisa montar a lista **inteira** antes de o seu laço ver o primeiro elemento. Se você parar no terceiro, o resto do trabalho foi jogado fora.

O caminho contrário é a função entregar os valores um a um, enquanto o laço os consome. Quem faz isso se chama **iterador**. Você já usou um: o `maps.Keys` não devolve uma slice de chaves, e sim um iterador, e o `slices.Sorted` o percorre.

Desde o Go 1.23, o `for range` aceita um iterador escrito por você. Ele é só uma função, de um formato combinado.

## A função que recebe yield

O formato é este: uma função que recebe outra função, chamada por convenção de `yield`, e a chama uma vez para cada valor.

```go
func Contar(n int) iter.Seq[int] {
	return func(yield func(int) bool) {
		for i := range n {
			if !yield(i) {
				return
			}
		}
	}
}

for v := range Contar(3) {
	fmt.Println(v)
}
```

São duas funções, uma dentro da outra. A de fora, `Contar`, recebe os parâmetros e devolve a de dentro. A de dentro é o iterador. O tipo `iter.Seq[int]` é só um nome para `func(yield func(int) bool)`: um iterador de valores `int`.

O segredo está em quem é o `yield`. O compilador transforma o **corpo do seu laço** numa função e a passa para o iterador. Cada `yield(i)` roda o corpo uma vez, com `v` valendo `i`, e só volta quando ele termina. Os dois se revezam, e nunca rodam ao mesmo tempo:

```figure iterator-yield
O laço e o iterador se alternam: cada `yield` é uma volta.
```

Não há goroutine nem canal nessa história. São chamadas de função comuns, e o compilador costuma juntar tudo num laço só. Somar cem milhões de números com `range Contar(n)` ou com `range n` leva o mesmo tempo num M4 Pro: 0,25 nanossegundo por volta.

## O que o bool quer dizer

O `yield` devolve `true` quando o laço quer o próximo valor, e `false` quando ele acabou antes da hora, por um `break` ou um `return`. Recebendo `false`, o iterador tem de parar e voltar.

Se ele abriu alguma coisa, como um arquivo, feche-a num `defer` dentro da função do `yield`. O `defer` roda quando a sequência acaba, quando o laço sai antes e também quando o corpo do laço entra em pânico, caso em que o `yield` nem chega a voltar.

Quem ignora a resposta e chama o `yield` de novo faz o programa entrar em pânico:

```go,should_panic
func Teimoso(n int) iter.Seq[int] {
	return func(yield func(int) bool) {
		for i := range n {
			yield(i)
		}
	}
}

for v := range Teimoso(5) {
	if v == 2 {
		break
	}
	fmt.Println(v)
}
```

O erro é traiçoeiro, porque sem o `break` tudo funciona. Escreva sempre `if !yield(v) { return }`. Se o iterador chama outra função que também entrega valores, a resposta tem de subir por ela até quem começou.

## Dois valores por volta

Para laços com duas variáveis, existe o `iter.Seq2`, cujo `yield` recebe dois valores. Eles podem ser o que fizer sentido: índice e elemento, chave e valor, resultado e erro.

```go
func Pares[T any](lista []T) iter.Seq2[T, T] {
	return func(yield func(T, T) bool) {
		for i := 0; i+1 < len(lista); i += 2 {
			if !yield(lista[i], lista[i+1]) {
				return
			}
		}
	}
}

for nome, cidade := range Pares([]string{"Ana", "Recife", "Bia", "Olinda"}) {
	fmt.Println(nome, "mora em", cidade)
}
```

O par de resultado e erro serve para o que pode falhar no meio, como ler um arquivo: `for linha, err := range Linhas(arquivo)`. O laço confere o `err` a cada volta, e o iterador para depois de entregar o primeiro.

## O que já vem pronto

A biblioteca padrão fala essa língua dos dois lados. De um lado, funções que **devolvem** iteradores: `slices.Values(s)` e `slices.All(s)`, `maps.Keys(m)` e `maps.Values(m)`, e, desde o Go 1.24, `strings.SplitSeq` e `strings.Lines`, que cortam um texto sem montar a lista de pedaços. Do outro, funções que os **consomem**: `slices.Collect` junta tudo numa slice, e `slices.Sorted` faz o mesmo em ordem.

```go
for parte := range strings.SplitSeq("nome=Ana;cidade=Recife", ";") {
	chave, valor, _ := strings.Cut(parte, "=")
	fmt.Println(chave, valor)
}

precos := map[string]int{"pão": 2, "café": 9, "bolo": 7}
fmt.Println(slices.Sorted(maps.Keys(precos)))
fmt.Println(slices.Collect(maps.Values(map[string]int{"só": 1})))
```

Como o meio é sempre `iter.Seq`, dá para encaixar uma função sua entre os dois. Um filtro recebe um iterador e devolve outro:

```go
func Filtrar[T any](seq iter.Seq[T], serve func(T) bool) iter.Seq[T] {
	return func(yield func(T) bool) {
		for v := range seq {
			if serve(v) && !yield(v) {
				return
			}
		}
	}
}

curtas := Filtrar(slices.Values([]string{"go", "rust", "c", "zig"}), func(s string) bool { return len(s) <= 2 })
fmt.Println(slices.Collect(curtas))
```

Nada acontece na linha que cria `curtas`. O filtro só roda quando alguém percorre o resultado, e só até onde esse alguém for.

## O que se ganha, e o que se perde

O ganho principal é memória. Montar uma slice de dez milhões de números com `append` pediu 469 MB ao longo do caminho e levou 24 milissegundos; percorrer os mesmos números com o iterador não alocou nada e levou 2,5. O segundo ganho é poder parar: uma sequência pode ser enorme, ou nem ter fim, e o laço paga só pelo que usa.

```go
func Dobros(n int) iter.Seq[int] {
	return func(yield func(int) bool) {
		for {
			if !yield(n) {
				return
			}
			n *= 2
		}
	}
}

for v := range Dobros(1) {
	if v > 1000 {
		fmt.Println("o primeiro acima de mil é", v)
		break
	}
}
```

O que se perde é o que a slice dava de graça: saber o tamanho, voltar atrás, pegar o décimo elemento. Percorrer um iterador duas vezes faz o trabalho duas vezes, e alguns, como o que lê da rede, só servem para uma. Repare também em `Dobros`: ele muda o próprio parâmetro, e por isso um segundo laço sobre o **mesmo** iterador continuaria do ponto em que o primeiro parou. Guarde o estado em variáveis de dentro da função do `yield`, a não ser que queira isso.

Se os valores já estão numa slice, devolva a slice. O iterador vale quando montar a lista custaria caro, quando quem usa pode parar no meio, ou quando você quer esconder como a sua coleção guarda as coisas.

Uma última ferramenta: o `for range` percorre **um** iterador por vez. Para andar em dois ao mesmo tempo, comparando um com o outro, o `iter.Pull` inverte os papéis e devolve uma função que você chama para pedir o próximo valor. Ela custa mais, 37 nanossegundos por valor na mesma máquina, e vem com um `parar` que você deve chamar com `defer`.

```go
proximo, parar := iter.Pull(slices.Values([]string{"a", "b"}))
defer parar()
fmt.Println(proximo())
fmt.Println(proximo())
fmt.Println(proximo())
```
