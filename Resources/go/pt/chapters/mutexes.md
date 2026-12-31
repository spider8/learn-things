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

```figure lost-update
Escolha quem anda a cada passo. Quando as duas leem 41, um incremento some.
```

Há 20 jeitos de intercalar os três passos de uma com os três da outra, e em 18 deles um incremento se perde. Só salvam os dois em que uma termina antes de a outra começar. É isso que uma trava faz: não acelera nada, só proíbe os 18.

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
  exercise.Increment.func1()
      counter.go:12 +0x3c
Previous write at 0x00c000012345 by goroutine 7:
  ...
```

O detector só acusa uma corrida que acontece naquela execução: um teste que passa com `-race` não prova que o código não tem nenhuma. No Mac, ele vem pronto com o Go; no Linux e no Windows, pede também um compilador de C.

No Rascunho, ponha `// go run -race` na primeira linha para ligar o detector no seu programa. Neste app, os exercícios do capítulo rodam com `-race`, e os testes põem muitas goroutines disputando o mesmo dado, para a corrida ter chance de acontecer.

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

A trava em si é barata; a fila é que custa. Medido num M4 Pro, um par `Lock` e `Unlock` com a trava livre levou 2 nanossegundos, e com 12 goroutines disputando, perto de 100 por volta. Por isso não se busca nada na rede nem no disco com uma trava na mão: dez milissegundos lá dentro são dez milissegundos para cada uma da fila.

Além de deixar passar uma por vez, a trava garante o que a próxima vê. Vale a regra do **acontece antes**, do capítulo anterior: tudo que uma goroutine escreveu antes do `Unlock` está visível para quem fizer o `Lock` seguinte da mesma trava. Sem a trava dos dois lados, não há essa ligação, e uma leitura pode devolver um valor velho mesmo depois de a escrita ter acontecido.

## A trava mora junto do dado

O jeito de Go de organizar isso é pôr o mutex na mesma struct que o dado que ele protege, com os campos em minúsculas, e só deixar mexer nesse dado pelos métodos:

```go
type Counter struct {
	mu      sync.Mutex
	values map[string]int
}

func NewCounter() *Counter {
	return &Counter{values: map[string]int{}}
}

func (c *Counter) Add(key string) {
	c.mu.Lock()
	defer c.mu.Unlock()
	c.values[key]++
}

func (c *Counter) Value(key string) int {
	c.mu.Lock()
	defer c.mu.Unlock()
	return c.values[key]
}

visits := NewCounter()
var wg sync.WaitGroup
for range 50 {
	wg.Go(func() { visits.Add("home") })
}
wg.Wait()
fmt.Println(visits.Value("home"))
```

O `defer c.mu.Unlock()` logo depois do `Lock` garante que a trava é solta em qualquer saída da função, inclusive num `return` no meio ou num pânico. Esquecer um `Unlock` trava o programa para sempre na próxima tentativa. O mesmo acontece se um método que já travou chama outro que trava o mesmo mutex: a trava não reconhece quem está com ela, e a goroutine espera por si mesma.

Repare também que a leitura em `Value` trava. Ler sem travar enquanto outra goroutine escreve também é uma corrida, pela razão da seção anterior: quem não passou pela trava não tem garantia sobre o que vê.

## Nunca copie um mutex

Um mutex copiado é outra trava, e a proteção some sem ninguém perceber. Por isso os métodos de uma struct com mutex usam receptor por ponteiro, e o `go vet` avisa quando alguém esquece:

```go,aviso
type Scoreboard struct {
	mu     sync.Mutex
	points int
}

func (s Scoreboard) Value() int {
	s.mu.Lock()
	defer s.mu.Unlock()
	return s.points
}

var s Scoreboard
fmt.Println(s.Value())
```

O programa compila e roda, mas cada chamada de `Value` trava a sua própria cópia, e a leitura fica desprotegida. Com `func (s *Scoreboard) Value()`, o aviso some.

## Leitores e escritores

Quando o dado é muito lido e pouco escrito, o `sync.RWMutex` deixa vários leitores entrarem juntos e só exige exclusividade de quem escreve. `RLock` e `RUnlock` para ler; `Lock` e `Unlock` para escrever:

```go
type Cache struct {
	mu    sync.RWMutex
	data map[string]string
}

func (c *Cache) Get(key string) (string, bool) {
	c.mu.RLock()
	defer c.mu.RUnlock()
	v, ok := c.data[key]
	return v, ok
}

func (c *Cache) Set(key, value string) {
	c.mu.Lock()
	defer c.mu.Unlock()
	c.data[key] = value
}

c := &Cache{data: map[string]string{}}
c.Set("idioma", "pt-BR")
fmt.Println(c.Get("idioma"))
```

```figure mutex-queue
Quanto mais tempo com a trava, maior a fila. Com `RWMutex`, os leitores entram juntos.
```

Um escritor na fila barra os leitores que chegam depois dele. Sem essa regra, um fluxo constante de leituras deixaria a escrita esperando para sempre. Ela traz uma armadilha: uma goroutine que já está com um `RLock` não pode pedir outro. Se um escritor chegou entre os dois, o segundo pedido espera o escritor, que espera o primeiro, e ninguém anda.

Na dúvida, comece com o `Mutex` simples. O `RWMutex` faz mais conta em cada entrada e só ganha quando as leituras dominam de verdade e demoram. Uma medição diz isso melhor que a intuição.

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

Livre, um `Add` custou os mesmos 2 nanossegundos do mutex; com 12 goroutines no mesmo contador, perto de 40, menos da metade. Os núcleos ainda disputam a mesma memória, mas ninguém para nem é acordado.

Os atômicos servem para contadores e sinais isolados. Quando duas variáveis precisam mudar juntas (um saldo e um histórico, por exemplo), cada uma atômica não basta: entre as duas operações, outra goroutine pode ver a primeira mudada e a segunda não. Aí é mutex.

## A conferência e a mudança na mesma trava

Uma conta tem 100, e chegam dois saques de 80. O código abaixo trava em todo acesso ao saldo, e por isso não tem corrida de dados nenhuma. Mesmo assim, ele pode deixar a conta em -60:

```go
type Account struct {
	mu    sync.Mutex
	balance int
}

func (a *Account) Balance() int {
	a.mu.Lock()
	defer a.mu.Unlock()
	return a.balance
}

func (a *Account) Take(amount int) {
	a.mu.Lock()
	defer a.mu.Unlock()
	a.balance -= amount
}

account := &Account{balance: 100}
var wg sync.WaitGroup
for range 2 {
	wg.Go(func() {
		if account.Balance() >= 80 {
			time.Sleep(time.Millisecond) // consulta o limite do dia
			account.Take(80)
		}
	})
}
wg.Wait()
fmt.Println("saldo", account.Balance())
```

O problema está entre as duas travas. O `Balance` devolve 100 e solta; quando o `Take` roda, o 100 já pode ter mudado. O `Sleep` só faz o intervalo durar o bastante para você ver o -60 em quase toda execução: sem ele, o defeito continua lá e aparece uma vez em muitas.

```figure check-then-act
Cada passo está protegido, e o saldo fica negativo mesmo assim. A conferência e o saque precisam da mesma trava.
```

Isso se chama **condição de corrida**, e não é a mesma coisa que corrida de dados. A corrida de dados é um acesso sem proteção, e o `-race` a encontra. A condição de corrida é um resultado que depende de quem chega primeiro, e o `-race` fica quieto, porque cada acesso está certo. O defeito está na decisão, tomada com um valor que venceu.

A regra: a **decisão e a mudança** que depende dela ficam na mesma seção crítica. Em vez de oferecer `Balance` e `Take` e deixar a conta para quem chama, o tipo oferece um `Withdraw` que confere e tira de uma vez, e devolve se deu certo.

## Duas travas, sempre na mesma ordem

Uma transferência mexe em duas contas, e precisa das duas travas ao mesmo tempo. Se cada transferência trava primeiro a conta de origem, duas transferências opostas podem se prender uma à outra:

```go,should_panic
var account1, account2 sync.Mutex
var wg sync.WaitGroup
wg.Go(func() {
	account1.Lock()
	time.Sleep(10 * time.Millisecond)
	account2.Lock()
})
wg.Go(func() {
	account2.Lock()
	time.Sleep(10 * time.Millisecond)
	account1.Lock()
})
wg.Wait()
```

A primeira segura a conta 1 e espera a 2. A segunda segura a 2 e espera a 1. Nenhuma das duas vai soltar o que tem, e a espera fecha um círculo.

```figure lock-order
Cada uma segura o que a outra espera. Com uma ordem única, o círculo não fecha.
```

Aqui o runtime acusou o deadlock porque não sobrou nenhuma goroutine para rodar. Num servidor, o resto do programa segue atendendo, e as duas contas ficam presas em silêncio.

O remédio é uma ordem única: quem precisa de várias travas pega sempre na mesma sequência, por exemplo a conta de menor número antes. Quem chega depois espera logo na primeira, sem segurar nada que alguém queira. Se a ordem não é natural, vale a pena perguntar se uma trava só, para as duas contas, não resolve.

## Uma vez só, com sync.Once

Às vezes a pergunta não é quem entra primeiro, e sim como fazer algo uma vez só: ler a configuração, montar uma tabela, abrir uma conexão, na primeira vez em que alguém precisar. Um `if table == nil` tem o mesmo defeito do saque, a decisão separada da mudança. O pacote `sync` traz a solução pronta:

```go
var table = sync.OnceValue(func() map[string]int {
	fmt.Println("montando a tabela")
	return map[string]int{"PP": 1, "P": 2, "M": 3}
})

var wg sync.WaitGroup
for range 3 {
	wg.Go(func() { fmt.Println(table()["M"]) })
}
wg.Wait()
```

`montando a tabela` aparece uma vez, e as três recebem o mesmo mapa. Quem chega enquanto a função roda espera por ela, e tudo que ela escreveu fica visível para todas. O `sync.OnceValue` devolve uma função que guarda o resultado; o `sync.Once`, mais antigo, só executa, com `once.Do(f)`.

## Canal ou mutex?

As duas ferramentas resolvem problemas diferentes. Um canal **passa** um dado de uma goroutine para outra, e quem recebe passa a ser o único dono; é o certo para filas de trabalho, resultados e avisos de que algo terminou. Um mutex **protege** um dado que fica parado num lugar e que várias goroutines consultam; é o certo para caches, contadores e estado compartilhado.

Se você se pegar montando uma goroutine só para guardar um mapa e respondendo pedidos por canais, um mutex provavelmente fica mais simples. Se estiver travando e destravando para passar um valor de uma goroutine a outra, um canal provavelmente fica mais claro.
