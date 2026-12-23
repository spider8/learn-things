## Quando duas goroutines mexem no mesmo dado

O capítulo anterior terminou com goroutines escrevendo cada uma no seu lugar. Agora o caso difícil: cem goroutines somando um ao **mesmo** contador, mil vezes cada.

```go
total := 0
var wg sync.WaitGroup
for range 100 {
	wg.Go(func() {
		for range 1000 {
			total++
		}
	})
}
wg.Wait()
fmt.Println(total)
```

O certo seria 100000, e quase nunca é. O `total++` parece uma operação só, mas são três: ler o valor, somar um, gravar. Duas goroutines leem 41 ao mesmo tempo, as duas gravam 42, e um incremento some. Rode algumas vezes: o número muda a cada execução.

Isso se chama **corrida de dados**: duas goroutines acessam a mesma variável ao mesmo tempo, e pelo menos uma escreve. E o estrago pode ir além de um número errado. Num valor que ocupa mais de uma palavra da memória, como uma slice, um texto ou uma interface, a leitura pode pegar metade do valor antigo e metade do novo. O modelo de memória do Go avisa que isso pode corromper a memória do programa, e trata toda corrida como defeito.

## O detector de corridas

O Go vem com um detector: compile ou teste com `-race`, e o programa avisa quando duas goroutines se cruzam numa variável sem sincronização, com as duas linhas envolvidas.

Este é o programa do começo do capítulo, agora com o detector ligado. Execute e leia o relatório: ele traz a linha do acesso de agora e a do anterior (`Previous`), que aqui são a mesma.

```go,corrida
total := 0
var wg sync.WaitGroup
for range 100 {
	wg.Go(func() {
		for range 1000 {
			total++
		}
	})
}
wg.Wait()
fmt.Println(total)
```

Em testes, o relatório é o mesmo:

```text
$ go test -race
==================
WARNING: DATA RACE
Read at 0x00c000012345 by goroutine 8:
  exercicio.Somar.func1()
      contador.go:12 +0x3c
Previous write at 0x00c000012345 by goroutine 7:
  ...
```

O detector só acusa uma corrida que acontece naquela execução: um teste que passa com `-race` não prova que o código não tem nenhuma. No Mac, ele vem pronto com o Go; no Linux e no Windows, pede também um compilador de C.

No Rascunho, ponha `// go run -race` na primeira linha para ligar o detector no seu programa. Neste app, os exercícios do capítulo rodam com `-race`. Ele só acusa a corrida que acontece naquela execução, e por isso os testes põem muitas goroutines disputando o mesmo dado.

## sync.Mutex

Um **mutex** (de *mutual exclusion*) é uma trava: só uma goroutine por vez passa do `Lock` até o `Unlock`. As outras esperam na porta.

```go
var (
	mu    sync.Mutex
	total int
	wg    sync.WaitGroup
)
for range 100 {
	wg.Go(func() {
		for range 1000 {
			mu.Lock()
			total++
			mu.Unlock()
		}
	})
}
wg.Wait()
fmt.Println(total)
```

Agora dá 100000 sempre. O trecho entre `Lock` e `Unlock` é a **seção crítica**, e convém que seja curta: enquanto uma goroutine está dentro, todas as outras que querem a mesma trava estão paradas.

## A trava mora junto do dado

O jeito de Go de organizar isso é pôr o mutex na mesma struct que o dado que ele protege, com os campos em minúsculas, e só deixar mexer nesse dado pelos métodos:

```go
type Contador struct {
	mu      sync.Mutex
	valores map[string]int
}

func NovoContador() *Contador {
	return &Contador{valores: map[string]int{}}
}

func (c *Contador) Somar(chave string) {
	c.mu.Lock()
	defer c.mu.Unlock()
	c.valores[chave]++
}

func (c *Contador) Valor(chave string) int {
	c.mu.Lock()
	defer c.mu.Unlock()
	return c.valores[chave]
}

visitas := NovoContador()
var wg sync.WaitGroup
for range 50 {
	wg.Go(func() { visitas.Somar("home") })
}
wg.Wait()
fmt.Println(visitas.Valor("home"))
```

O `defer c.mu.Unlock()` logo depois do `Lock` garante que a trava é solta em qualquer saída da função, inclusive num `return` no meio ou num pânico. Esquecer um `Unlock` trava o programa para sempre na próxima tentativa. O mesmo acontece se um método que já travou chama outro que trava o mesmo mutex: a trava não reconhece quem está com ela, e a goroutine espera por si mesma.

Repare também que a leitura em `Valor` trava. Ler sem travar enquanto outra goroutine escreve também é uma corrida.

## Nunca copie um mutex

Um mutex copiado é outra trava, e a proteção some sem ninguém perceber. Por isso os métodos de uma struct com mutex usam receptor por ponteiro, e o `go vet` avisa quando alguém esquece:

```go,aviso
type Placar struct {
	mu     sync.Mutex
	pontos int
}

func (p Placar) Valor() int {
	p.mu.Lock()
	defer p.mu.Unlock()
	return p.pontos
}

var p Placar
fmt.Println(p.Valor())
```

O programa compila e roda, mas cada chamada de `Valor` trava a sua própria cópia, e a leitura fica desprotegida. Com `func (p *Placar) Valor()`, o aviso some.

## Leitores e escritores

Quando o dado é muito lido e pouco escrito, o `sync.RWMutex` deixa vários leitores entrarem juntos e só exige exclusividade de quem escreve. `RLock` e `RUnlock` para ler; `Lock` e `Unlock` para escrever:

```go
type Cache struct {
	mu    sync.RWMutex
	dados map[string]string
}

func (c *Cache) Ler(chave string) (string, bool) {
	c.mu.RLock()
	defer c.mu.RUnlock()
	v, ok := c.dados[chave]
	return v, ok
}

func (c *Cache) Gravar(chave, valor string) {
	c.mu.Lock()
	defer c.mu.Unlock()
	c.dados[chave] = valor
}

c := &Cache{dados: map[string]string{}}
c.Gravar("idioma", "pt-BR")
fmt.Println(c.Ler("idioma"))
```

Na dúvida, comece com o `Mutex` simples. O `RWMutex` só ganha quando as leituras dominam de verdade, e uma medição diz isso melhor que a intuição.

## Contadores atômicos

Para um número só, o pacote `sync/atomic` tem tipos cujas operações são indivisíveis no próprio processador, sem trava:

```go
var total atomic.Int64
var wg sync.WaitGroup
for range 100 {
	wg.Go(func() {
		for range 1000 {
			total.Add(1)
		}
	})
}
wg.Wait()
fmt.Println(total.Load())
```

Os atômicos servem para contadores e sinais isolados. Quando duas variáveis precisam mudar juntas (um saldo e um histórico, por exemplo), cada uma atômica não basta: entre as duas operações, outra goroutine pode ver a primeira mudada e a segunda não. Aí é mutex.

## Canal ou mutex?

As duas ferramentas resolvem problemas diferentes. Um canal **passa** um dado de uma goroutine para outra, e quem recebe passa a ser o único dono; é o certo para filas de trabalho, resultados e avisos de que algo terminou. Um mutex **protege** um dado que fica parado num lugar e que várias goroutines consultam; é o certo para caches, contadores e estado compartilhado.

Se você se pegar montando uma goroutine só para guardar um mapa e respondendo pedidos por canais, um mutex provavelmente fica mais simples. Se estiver travando e destravando para passar um valor de uma goroutine a outra, um canal provavelmente fica mais claro.
