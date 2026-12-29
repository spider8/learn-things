## Uma fila e alguns trabalhadores

Uma pasta tem dez mil fotos para reduzir. Uma por vez, usa um núcleo só. Dez mil goroutines de uma vez também não servem: elas disputam os mesmos núcleos, e cada uma abre uma foto na memória. O meio-termo é um número fixo de **trabalhadores**, goroutines que pegam tarefas de uma fila até ela acabar.

As peças são as dos capítulos anteriores: um canal de tarefas, outro de resultados, e um `WaitGroup` que diz quando todos terminaram, para fechar o canal de resultados:

```go
func Trabalhador(tarefas <-chan int, resultados chan<- int) {
	for n := range tarefas {
		resultados <- n * n
	}
}

tarefas := make(chan int)
resultados := make(chan int)
var wg sync.WaitGroup
for range 3 {
	wg.Go(func() { Trabalhador(tarefas, resultados) })
}
go func() {
	for n := range 10 {
		tarefas <- n
	}
	close(tarefas)
}()
go func() {
	wg.Wait()
	close(resultados)
}()

soma := 0
for r := range resultados {
	soma += r
}
fmt.Println(soma)
```

Cada `close` tem uma razão. Fechar `tarefas` encerra o `for range` de cada trabalhador. Fechar `resultados` encerra o laço da `main`, e só pode acontecer depois que **todos** pararam de enviar; por isso quem fecha é uma goroutine à parte, que espera o `Wait`. Os resultados chegam em qualquer ordem, mas a soma é sempre a mesma.

Ninguém decide de antemão quem faz o quê. Quem acaba uma tarefa recebe a próxima do canal, e o trabalho se equilibra sozinho mesmo quando as tarefas têm tamanhos diferentes:

```figure worker-pool
As mesmas tarefas com 1 a 4 trabalhadores, e o tempo até a última terminar.
```

O tempo total tem dois limites que nenhum trabalhador a mais vence: a soma dividida pelo número de trabalhadores, e a tarefa mais longa. Se o trabalho é **conta**, mais trabalhadores que núcleos não ajuda, e `runtime.NumCPU()` é um bom começo. Se é **espera**, como rede, o número certo depende de quanto o outro lado aguenta, e só medindo se descobre.

## Um limite sem trabalhadores

Às vezes a fila de trabalhadores é mais do que se precisa. Você só quer disparar uma goroutine por tarefa, sem deixar que mais de três rodem juntas, porque o servidor do outro lado não aguenta. Um canal com buffer faz esse papel: ele vira um **semáforo**, em que cada casa é uma permissão.

```go
limite := make(chan struct{}, 3)
var wg sync.WaitGroup
var rodando, pico atomic.Int64
for range 12 {
	wg.Go(func() {
		limite <- struct{}{}        // pega uma permissão, ou espera
		defer func() { <-limite }() // devolve ao sair

		n := rodando.Add(1)
		for p := pico.Load(); n > p && !pico.CompareAndSwap(p, n); p = pico.Load() {
		}
		time.Sleep(5 * time.Millisecond)
		rodando.Add(-1)
	})
}
wg.Wait()
fmt.Println("no máximo", pico.Load(), "ao mesmo tempo")
```

O quarto envio encontra o canal cheio e espera, até uma das três primeiras tirar o seu valor. O valor não importa, e por isso o canal é de `struct{}`. O `defer` garante a devolução em qualquer saída: uma permissão perdida diminuiria o limite para sempre.

As doze goroutines existem desde o começo; só três trabalham. Isso é bom para centenas de tarefas. Para milhões, prefira os trabalhadores, que não criam goroutine por tarefa e seguram a leitura da entrada no ritmo do trabalho.

## Etapas ligadas por canais

Quando o trabalho tem fases, cada fase pode ser uma função que recebe um canal e devolve outro. Ligadas uma na outra, elas formam um *pipeline*: enquanto a última etapa trata o primeiro valor, a primeira já produz o terceiro.

```go
func Gerar(ate int) <-chan int {
	saida := make(chan int)
	go func() {
		defer close(saida)
		for n := 1; n <= ate; n++ {
			saida <- n
		}
	}()
	return saida
}

func Quadrado(entrada <-chan int) <-chan int {
	saida := make(chan int)
	go func() {
		defer close(saida)
		for n := range entrada {
			saida <- n * n
		}
	}()
	return saida
}

for q := range Quadrado(Gerar(4)) {
	fmt.Println(q)
}
```

A regra que faz isso funcionar: **cada etapa fecha a sua própria saída**, quando a entrada acaba. O fim se propaga sozinho, do começo ao fim da linha. A ordem também se mantém, porque há uma goroutine por etapa.

O ponto fraco aparece quando quem lê desiste. Se o laço do fim sair com um `break` depois do primeiro valor, `Quadrado` fica presa tentando enviar o segundo, e `Gerar`, o terceiro: duas goroutines vazadas. Falta um jeito de avisar as etapas de trás que ninguém mais quer nada, e esse é o assunto das próximas seções.

## Cancelar com context

Quem dispara um trabalho às vezes precisa mandar parar: o usuário fechou a página, o prazo acabou. Em Go, nenhuma goroutine mata outra. Ela só pode **avisar**, e a outra para quando olhar o aviso. O pacote `context` padroniza isso. Um `context.Context` é passado como primeiro parâmetro, e o método `Done` devolve um canal que é fechado na hora de parar:

```go
func Buscar(ctx context.Context, demora time.Duration) (string, error) {
	select {
	case <-time.After(demora):
		return "resposta", nil
	case <-ctx.Done():
		return "", ctx.Err()
	}
}

ctx, cancelar := context.WithTimeout(context.Background(), 100*time.Millisecond)
defer cancelar()
fmt.Println(Buscar(ctx, time.Millisecond))
fmt.Println(Buscar(ctx, time.Second))
```

O `context.Background()` é o ponto de partida, um contexto que nunca é cancelado. O `WithTimeout` cria a partir dele um contexto com prazo, e o `ctx.Err()` diz por que parou: `context.DeadlineExceeded` quando o prazo venceu, `context.Canceled` quando alguém chamou a função `cancelar`. Para cancelar só à mão, sem prazo, existe o `context.WithCancel`.

O aviso é o fechamento de um canal, e por isso alcança todos os que esperam de uma vez. É também o que faltava ao pipeline: cada envio vira um `select` entre `saida <- n` e `<-ctx.Done()`, e um cancelamento solta todas as etapas. Um laço que só faz conta não tem canal para esperar, e olha o `ctx.Err()` de vez em quando:

```go
func Contar(ctx context.Context) int {
	n := 0
	for ctx.Err() == nil {
		n++
	}
	return n
}

ctx, cancelar := context.WithTimeout(context.Background(), 5*time.Millisecond)
defer cancelar()
fmt.Println(Contar(ctx) > 0, ctx.Err())
```

Chame sempre a função de cancelar, com `defer`, mesmo quando tudo dá certo: ela solta o que o contexto guardou, como o relógio do prazo. O compilador ajuda, porque uma variável `cancelar` sem uso não compila, e o `go vet` avisa quando há um caminho que sai sem chamá-la.

## Um contexto cancela os de baixo

Um pedido a um servidor abre várias tarefas, e algumas abrem outras. Cada `With…` cria um contexto **filho** do que recebeu, e o conjunto forma uma árvore. A regra é uma só: cancelar um contexto cancela todos os que descendem dele, e nunca os de cima nem os do lado.

```figure context-tree
Cancele um contexto: param ele e todos os de baixo, nunca os de cima.
```

O prazo segue a mesma regra. Um filho pode pedir menos tempo que o pai, e nunca consegue mais: se o pai tem 50 milissegundos e o filho pede uma hora, os dois param em 50 milissegundos.

```go
pai, cancelarPai := context.WithTimeout(context.Background(), 50*time.Millisecond)
defer cancelarPai()
filho, cancelarFilho := context.WithTimeout(pai, time.Hour)
defer cancelarFilho()

inicio := time.Now()
<-filho.Done()
fmt.Println(filho.Err(), time.Since(inicio) < time.Second)
```

O `ctx.Err()` só distingue cancelamento de prazo. Quando interessa saber **por quê**, o `context.WithCancelCause` aceita um erro, e o `context.Cause` o devolve em qualquer descendente:

```go
ctx, cancelar := context.WithCancelCause(context.Background())
cancelar(errors.New("o usuário fechou a aba"))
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
func Baixar(ctx context.Context, pagina int) error {
	if pagina == 2 {
		return fmt.Errorf("página %d: não existe", pagina)
	}
	select {
	case <-time.After(5 * time.Second):
		return nil
	case <-ctx.Done():
		return ctx.Err()
	}
}

ctx, cancelar := context.WithCancel(context.Background())
defer cancelar()
var wg sync.WaitGroup
var uma sync.Once
var primeiro error
for pagina := range 4 {
	wg.Go(func() {
		if err := Baixar(ctx, pagina); err != nil {
			uma.Do(func() {
				primeiro = err
				cancelar()
			})
		}
	})
}
wg.Wait()
fmt.Println(primeiro)
```

A `main` volta na hora, e não em cinco segundos. O `Once` resolve duas coisas: guarda só o primeiro erro, e garante que os `context canceled` das outras, que são consequência dele, não o cubram. Ler `primeiro` depois do `Wait` é seguro, pela regra do acontece antes.

Esse padrão é tão usado que existe pronto fora da biblioteca padrão, no pacote `golang.org/x/sync/errgroup`. Ele tem o mesmo `Go` e um `Wait` que devolve o primeiro erro, com um `SetLimit` que faz o papel do semáforo.
