## Uma fila e alguns trabalhadores

Uma pasta tem dez mil fotos para reduzir. Uma por vez, usa um núcleo só. Dez mil goroutines de uma vez também não servem: elas disputam os mesmos núcleos, e cada uma abre uma foto na memória. O meio-termo é um número fixo de **trabalhadores**, goroutines que pegam tarefas de uma fila até ela acabar.

As peças são as dos capítulos anteriores: um canal de tarefas, outro de resultados, e um `WaitGroup` que diz quando todos terminaram, para fechar o canal de resultados:

```go
func Worker(jobs <-chan int, results chan<- int) {
	for n := range jobs {
		results <- n * n
	}
}

jobs := make(chan int)
results := make(chan int)
var wg sync.WaitGroup
for range 3 {
	wg.Go(func() { Worker(jobs, results) })
}
go func() {
	for n := range 10 {
		jobs <- n
	}
	close(jobs)
}()
go func() {
	wg.Wait()
	close(results)
}()

sum := 0
for r := range results {
	sum += r
}
fmt.Println(sum)
```

Cada `close` tem uma razão. Fechar `jobs` encerra o `for range` de cada trabalhador. Fechar `results` encerra o laço da `main`, e só pode acontecer depois que **todos** pararam de enviar; por isso quem fecha é uma goroutine à parte, que espera o `Wait`. Os resultados chegam em qualquer ordem, mas a soma é sempre a mesma.

Ninguém decide de antemão quem faz o quê. Quem acaba uma tarefa recebe a próxima do canal, e o trabalho se equilibra sozinho mesmo quando as tarefas têm tamanhos diferentes:

```figure worker-pool
As mesmas tarefas com 1 a 4 trabalhadores, e o tempo até a última terminar.
```

O tempo total tem dois limites que nenhum trabalhador a mais vence: a soma dividida pelo número de trabalhadores, e a tarefa mais longa. Se o trabalho é **conta**, mais trabalhadores que núcleos não ajuda, e `runtime.NumCPU()` é um bom começo. Se é **espera**, como rede, o número certo depende de quanto o outro lado aguenta, e só medindo se descobre.

## Um limite sem trabalhadores

Às vezes a fila de trabalhadores é mais do que se precisa. Você só quer disparar uma goroutine por tarefa, sem deixar que mais de três rodem juntas, porque o servidor do outro lado não aguenta. Um canal com buffer faz esse papel: ele vira um **semáforo**, em que cada casa é uma permissão.

```go
limit := make(chan struct{}, 3)
var wg sync.WaitGroup
var running, peak atomic.Int64
for range 12 {
	wg.Go(func() {
		limit <- struct{}{}        // pega uma permissão, ou espera
		defer func() { <-limit }() // devolve ao sair

		n := running.Add(1)
		for p := peak.Load(); n > p && !peak.CompareAndSwap(p, n); p = peak.Load() {
		}
		time.Sleep(5 * time.Millisecond)
		running.Add(-1)
	})
}
wg.Wait()
fmt.Println("no máximo", peak.Load(), "ao mesmo tempo")
```

O quarto envio encontra o canal cheio e espera, até uma das três primeiras tirar o seu valor. O valor não importa, e por isso o canal é de `struct{}`. O `defer` garante a devolução em qualquer saída: uma permissão perdida diminuiria o limite para sempre.

As doze goroutines existem desde o começo; só três trabalham. Isso é bom para centenas de tarefas. Para milhões, prefira os trabalhadores, que não criam goroutine por tarefa e seguram a leitura da entrada no ritmo do trabalho.

## Etapas ligadas por canais

Quando o trabalho tem fases, cada fase pode ser uma função que recebe um canal e devolve outro. Ligadas uma na outra, elas formam um *pipeline*: enquanto a última etapa trata o primeiro valor, a primeira já produz o terceiro.

```go
func Generate(upTo int) <-chan int {
	out := make(chan int)
	go func() {
		defer close(out)
		for n := 1; n <= upTo; n++ {
			out <- n
		}
	}()
	return out
}

func Square(in <-chan int) <-chan int {
	out := make(chan int)
	go func() {
		defer close(out)
		for n := range in {
			out <- n * n
		}
	}()
	return out
}

for s := range Square(Generate(4)) {
	fmt.Println(s)
}
```

A regra que faz isso funcionar: **cada etapa fecha a sua própria saída**, quando a entrada acaba. O fim se propaga sozinho, do começo ao fim da linha. A ordem também se mantém, porque há uma goroutine por etapa.

O ponto fraco aparece quando quem lê desiste. Se o laço do fim sair com um `break` depois do primeiro valor, `Square` fica presa tentando enviar o segundo, e `Generate`, o terceiro: duas goroutines vazadas. Falta um jeito de avisar as etapas de trás que ninguém mais quer nada, e esse é o assunto das próximas seções.

## Cancelar com context

Quem dispara um trabalho às vezes precisa mandar parar: o usuário fechou a página, o prazo acabou. Em Go, nenhuma goroutine mata outra. Ela só pode **avisar**, e a outra para quando olhar o aviso. O pacote `context` padroniza isso. Um `context.Context` é passado como primeiro parâmetro, e o método `Done` devolve um canal que é fechado na hora de parar:

```go
func Fetch(ctx context.Context, delay time.Duration) (string, error) {
	select {
	case <-time.After(delay):
		return "resposta", nil
	case <-ctx.Done():
		return "", ctx.Err()
	}
}

ctx, cancel := context.WithTimeout(context.Background(), 100*time.Millisecond)
defer cancel()
fmt.Println(Fetch(ctx, time.Millisecond))
fmt.Println(Fetch(ctx, time.Second))
```

O `context.Background()` é o ponto de partida, um contexto que nunca é cancelado. O `WithTimeout` cria a partir dele um contexto com prazo, e o `ctx.Err()` diz por que parou: `context.DeadlineExceeded` quando o prazo venceu, `context.Canceled` quando alguém chamou a função `cancel`. Para cancelar só à mão, sem prazo, existe o `context.WithCancel`.

O aviso é o fechamento de um canal, e por isso alcança todos os que esperam de uma vez. É também o que faltava ao pipeline: cada envio vira um `select` entre `out <- n` e `<-ctx.Done()`, e um cancelamento solta todas as etapas. Um laço que só faz conta não tem canal para esperar, e olha o `ctx.Err()` de vez em quando:

```go
func Count(ctx context.Context) int {
	n := 0
	for ctx.Err() == nil {
		n++
	}
	return n
}

ctx, cancel := context.WithTimeout(context.Background(), 5*time.Millisecond)
defer cancel()
fmt.Println(Count(ctx) > 0, ctx.Err())
```

Chame sempre a função de cancelar, com `defer`, mesmo quando tudo dá certo: ela solta o que o contexto guardou, como o relógio do prazo. O compilador ajuda, porque uma variável `cancel` sem uso não compila, e o `go vet` avisa quando há um caminho que sai sem chamá-la.

## Um contexto cancela os de baixo

Um pedido a um servidor abre várias tarefas, e algumas abrem outras. Cada `With…` cria um contexto **filho** do que recebeu, e o conjunto forma uma árvore. A regra é uma só: cancelar um contexto cancela todos os que descendem dele, e nunca os de cima nem os do lado.

```figure context-tree
Cancele um contexto: param ele e todos os de baixo, nunca os de cima.
```

O prazo segue a mesma regra. Um filho pode pedir menos tempo que o pai, e nunca consegue mais: se o pai tem 50 milissegundos e o filho pede uma hora, os dois param em 50 milissegundos.

```go
parent, cancelParent := context.WithTimeout(context.Background(), 50*time.Millisecond)
defer cancelParent()
child, cancelChild := context.WithTimeout(parent, time.Hour)
defer cancelChild()

start := time.Now()
<-child.Done()
fmt.Println(child.Err(), time.Since(start) < time.Second)
```

O `ctx.Err()` só distingue cancelamento de prazo. Quando interessa saber **por quê**, o `context.WithCancelCause` aceita um erro, e o `context.Cause` o devolve em qualquer descendente:

```go
ctx, cancel := context.WithCancelCause(context.Background())
cancel(errors.New("o usuário fechou a aba"))
fmt.Println(ctx.Err())
fmt.Println(context.Cause(ctx))
```

## Como usar um contexto sem estragá-lo

O pacote é pequeno, e as convenções dele contam mais que as funções. Todo código em Go as segue, e o seu se encaixa melhor se seguir também.

- O contexto é o **primeiro parâmetro**, e se chama `ctx`. Quem lê a assinatura já sabe que a função pode ser interrompida.
- Ele não se guarda numa struct. Um contexto vale para um pedido, e uma struct costuma viver mais que isso; guardado, ele cancelaria pedidos que não têm nada a ver.
- Passe o que recebeu, e não um `context.Background()` novo, que cortaria a árvore naquele ponto. Se ainda não sabe qual usar, o `context.TODO()` deixa isso escrito.
- O `context.WithValue` leva dados que atravessam o programa junto com o pedido, como um número de rastreio. Não serve para parâmetros comuns: um valor ali não aparece na assinatura, e a falta dele só se descobre rodando.

E lembre que o contexto só avisa. Uma goroutine que nunca olha `ctx.Done()` nem `ctx.Err()` continua rodando, com ou sem cancelamento.

## Parar no primeiro erro

Falta juntar as peças no caso mais comum: várias tarefas ao mesmo tempo, em que a falha de uma torna as outras inúteis. O primeiro erro é guardado e cancela o contexto; as outras veem o aviso e param.

```go
func Download(ctx context.Context, page int) error {
	if page == 2 {
		return fmt.Errorf("página %d: não existe", page)
	}
	select {
	case <-time.After(5 * time.Second):
		return nil
	case <-ctx.Done():
		return ctx.Err()
	}
}

ctx, cancel := context.WithCancel(context.Background())
defer cancel()
var wg sync.WaitGroup
var once sync.Once
var first error
for page := range 4 {
	wg.Go(func() {
		if err := Download(ctx, page); err != nil {
			once.Do(func() {
				first = err
				cancel()
			})
		}
	})
}
wg.Wait()
fmt.Println(first)
```

A `main` volta na hora, e não em cinco segundos. O `Once` resolve duas coisas: guarda só o primeiro erro, e garante que os `context canceled` das outras, que são consequência dele, não o cubram. Ler `first` depois do `Wait` é seguro, pela regra do acontece antes.

Esse padrão é tão usado que existe pronto fora da biblioteca padrão, no pacote `golang.org/x/sync/errgroup`. Ele tem o mesmo `Go` e um `Wait` que devolve o primeiro erro, com um `SetLimit` que faz o papel do semáforo.
