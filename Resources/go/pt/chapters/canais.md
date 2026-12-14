## Goroutines

Uma **goroutine** é uma função rodando ao mesmo tempo que o resto do programa. Basta escrever `go` antes de uma chamada:

```go
func Contar(nome string) {
	for i := range 3 {
		fmt.Println(nome, i)
	}
}

go Contar("goroutine")
Contar("main")
time.Sleep(10 * time.Millisecond)
```

Goroutines são baratas: começam com uns poucos kilobytes de pilha, que crescem quando precisam, e o runtime do Go as distribui entre as threads do sistema. Um programa com dez mil goroutines é normal; com dez mil threads, não.

Duas coisas para notar no exemplo. A ordem das linhas muda de uma execução para outra, porque as duas funções correm em paralelo. E o `time.Sleep` no fim está lá só porque, quando a `main` termina, o programa acaba, com ou sem goroutines rodando. Esperar com `Sleep` é um chute; o jeito certo de esperar é o assunto do resto do capítulo.

## Canais

Um **canal** é um cano tipado por onde goroutines trocam valores. Ele é criado com `make`, e a seta `<-` mostra a direção do dado: `c <- v` envia, `v := <-c` recebe.

```go
func Dobrar(n int, resultado chan int) {
	resultado <- n * 2
}

c := make(chan int)
go Dobrar(21, c)
fmt.Println(<-c)
```

Num canal criado assim, sem tamanho, o envio **espera** até alguém receber, e o recebimento espera até alguém enviar. Os dois lados se encontram, e é por isso que esse exemplo não precisa de `Sleep`: a `main` fica parada no `<-c` até a goroutine mandar o valor.

Essa espera é também o que o Go usa para sincronizar. A frase que resume a filosofia, um dos provérbios de Go: não comunique compartilhando memória; compartilhe memória comunicando.

## Deadlock

Se todas as goroutines estão paradas esperando um canal e ninguém mais pode destravá-las, o runtime percebe e encerra o programa com um erro fatal:

```go,should_panic
c := make(chan int)
c <- 1
fmt.Println(<-c)
```

A `main` envia, e o envio espera alguém receber. Só que quem receberia é a própria `main`, na linha seguinte, aonde ela nunca chega. O runtime acusa `all goroutines are asleep - deadlock!`.

## Canais com buffer

Um tamanho no `make` cria um canal com **buffer**: os envios só esperam quando o buffer está cheio, e os recebimentos, quando está vazio.

```go
fila := make(chan string, 2)
fila <- "primeiro"
fila <- "segundo"
fmt.Println(len(fila), cap(fila))
fmt.Println(<-fila)
fmt.Println(<-fila)
```

O buffer serve para absorver rajadas: quem produz não precisa parar a cada valor enquanto quem consome está ocupado. Mas ele não elimina o deadlock, só o adia até encher. No exemplo da seção anterior, `make(chan int, 1)` bastaria para o programa terminar: o único envio cabe no buffer, e a `main` chega à leitura. Com um segundo envio antes da leitura, o deadlock volta. Na dúvida, comece sem buffer.

## Fechar e percorrer

Quem envia pode **fechar** o canal com `close`, para avisar que não vem mais nada. Do outro lado, o `for range` sobre um canal recebe valores até o canal ser fechado e esvaziado:

```go
func Contagem(de int, c chan int) {
	for i := de; i > 0; i-- {
		c <- i
	}
	close(c)
}

c := make(chan int)
go Contagem(3, c)
for n := range c {
	fmt.Println(n)
}
fmt.Println("fim")
```

Depois de fechar o canal, ainda é possível receber os valores que ficaram no buffer. Quando ele esvazia, cada leitura devolve o valor zero do tipo e `ok == false`, sem esperar. A forma com `ok` diz se o valor veio de um envio de verdade. Antes de executar, preveja as duas linhas:

```go
c := make(chan int, 1)
c <- 7
close(c)
v, ok := <-c
fmt.Println(v, ok)
v, ok = <-c
fmt.Println(v, ok)
```

Enviar para um canal fechado é um pânico, e por isso a regra é: só quem envia fecha, e só quando terminou de enviar. Quem recebe nunca fecha.

```go,should_panic
c := make(chan int, 1)
close(c)
c <- 1
```

## Direção nos parâmetros

Um parâmetro pode declarar que a função só envia (`chan<- int`) ou só recebe (`<-chan int`). O compilador recusa o uso na direção errada, e quem lê a assinatura já sabe o papel de cada um:

```go,compile_fail,erro:cannot receive from send-only channel
func Produzir(saida chan<- int) {
	saida <- 1
	fmt.Println(<-saida)
}

c := make(chan int, 1)
Produzir(c)
```

Um `chan int` comum se converte sozinho para qualquer uma das duas direções na chamada.

## select

O `select` espera vários canais de uma vez e segue pelo primeiro que ficar pronto. Com `time.After`, que devolve um canal que recebe um valor depois de um tempo, ele vira um prazo:

```go
lento := make(chan string)
go func() {
	time.Sleep(50 * time.Millisecond)
	lento <- "resposta"
}()

select {
case r := <-lento:
	fmt.Println(r)
case <-time.After(10 * time.Millisecond):
	fmt.Println("desisti de esperar")
}
```

Um `default` no `select` roda quando nenhum canal está pronto, o que permite tentar enviar ou receber sem ficar parado:

```go
c := make(chan int, 1)
for i := range 3 {
	select {
	case c <- i:
		fmt.Println("enviei", i)
	default:
		fmt.Println("cheio, descartei", i)
	}
}
```

## Esperar várias goroutines

Para esperar um grupo de goroutines terminar, o pacote `sync` tem o `WaitGroup`. O método `Go` dispara uma função numa goroutine e conta; o `Wait` espera todas:

```go
var wg sync.WaitGroup
resultados := make([]int, 5)
for i := range 5 {
	wg.Go(func() {
		resultados[i] = i * i
	})
}
wg.Wait()
fmt.Println(resultados)
```

Cada goroutine escreve numa posição diferente da slice, então não há disputa. Quando várias goroutines escrevem **no mesmo** lugar, é preciso mais do que esperar: esse é o assunto do capítulo de mutexes.

## Um padrão: trabalhadores

Juntando as peças: uma fila de tarefas num canal, alguns trabalhadores lendo dela, e os resultados voltando por outro canal. O `WaitGroup` diz quando todos terminaram, para fechar o canal de resultados:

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

Os resultados chegam em qualquer ordem, mas a soma é sempre a mesma. É o formato de muito servidor e ferramenta escrita em Go: o trabalho se divide sozinho entre quantos trabalhadores houver.
