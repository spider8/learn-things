## Goroutines

Um programa que busca cinco páginas, uma depois da outra, passa quase o tempo todo parado, esperando a rede. Se ele puder esperar pelas cinco ao mesmo tempo, leva o tempo da mais lenta, e não a soma. Em Go, isso se faz com uma **goroutine**: uma função que roda ao mesmo tempo que o resto do programa. Basta escrever `go` antes da chamada:

```go
func Contar(nome string) {
	for i := range 3 {
		fmt.Println(nome, i)
		time.Sleep(time.Millisecond)
	}
}

go Contar("goroutine")
Contar("main")
time.Sleep(10 * time.Millisecond)
```

Rode algumas vezes: a ordem das linhas muda, porque as duas funções andam ao mesmo tempo e nada define qual imprime primeiro. Agora apague o `Sleep` de dentro do laço. A `main` passa a sair inteira na frente em quase todas as execuções, porque ela termina o laço em microssegundos, enquanto a goroutine nova ainda espera a vez de rodar. A saída fica sempre igual, e mesmo assim a ordem não é garantida: contar com ela é o erro.

O `time.Sleep` do fim está lá por outro motivo. Quando a `main` termina, o programa acaba, com ou sem goroutines rodando. Esperar com `Sleep` é um chute; o jeito certo de esperar é o assunto do resto do capítulo.

Duas palavras parecidas descrevem coisas diferentes. **Concorrência** é ter várias tarefas em andamento, cada uma num ponto; **paralelismo** é ter várias avançando no mesmo instante. Num processador de um núcleo só existe a primeira: as goroutines se revezam. Com vários núcleos existem as duas, e o programa é o mesmo.

Goroutines são baratas. Cada uma começa com 2 KB de pilha, que cresce quando precisa, e criar uma e esperar por ela leva algumas centenas de nanossegundos. Medidas num Mac, cem mil goroutines paradas ocuparam 2,8 KB cada uma, 280 MB no total. Um programa com dez mil goroutines é normal; com dez mil threads, não.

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

O `make` é obrigatório: o valor zero de um canal é `nil`, e enviar ou receber num canal `nil` espera para sempre.

Essa espera é também o que o Go usa para sincronizar. A frase que resume a filosofia, um dos provérbios de Go: não comunique compartilhando memória; compartilhe memória comunicando.

## Deadlock

Se todas as goroutines estão paradas esperando umas pelas outras, ninguém mais pode destravá-las. O runtime percebe e encerra o programa com um erro fatal:

```go,should_panic
c := make(chan int)
c <- 1
fmt.Println(<-c)
```

A `main` envia, e o envio espera alguém receber. Só que quem receberia é a própria `main`, na linha seguinte, aonde ela nunca chega. O runtime acusa `all goroutines are asleep - deadlock!`.

O runtime descobre isso contando: se nenhuma goroutine pode rodar e nada mais vai acordar alguma, acabou. Quem espera um relógio ou a rede ainda pode ser acordado, e por isso um servidor parado, à espera de conexões, nunca é acusado de deadlock.

A mesma conta explica o limite da detecção: ela só vale quando estão **todas** paradas. Se uma goroutine fica presa num canal enquanto o resto do programa segue, ninguém avisa, e ela ocupa memória até o programa acabar. Isso se chama **vazamento** de goroutine, e a seção do `select` mostra o caso mais comum.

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

Na figura, comece com capacidade 0 e envie: quem envia para com o valor na mão. Depois compare com 2, e termine deixando a `main` sozinha dos dois lados.

```figure channel-buffer
Envie e receba com capacidade de 0 a 3 e veja quem fica esperando.
```

Por dentro, um canal é uma fila circular de tamanho fixo, com uma trava que protege tudo e duas filas de goroutines paradas: as que querem enviar e as que querem receber. O envio olha primeiro se há alguém à espera de um valor, e nesse caso entrega direto. Sem ninguém à espera, usa uma casa livre; sem casa livre, entra na fila e para.

Parar e acordar goroutines é a parte cara. Medido num M4 Pro, passar um valor sem buffer custou perto de 100 nanossegundos, e com um buffer de 128, perto de 30, porque a maioria dos envios encontra vaga. É pouco nos dois casos: a diferença só pesa quando o trabalho feito com cada valor é menor que isso.

O buffer serve para absorver rajadas: quem produz não precisa parar a cada valor enquanto quem consome está ocupado. Mas ele não elimina o deadlock, só o adia até encher. No exemplo da seção anterior, `make(chan int, 1)` bastaria para o programa terminar; com um segundo envio antes da leitura, o deadlock volta. E, se quem produz é sempre mais rápido, qualquer buffer enche. Na dúvida, comece sem.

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

Enviar para um canal fechado é um pânico, fechar duas vezes também, e por isso a regra é: só quem envia fecha, e só quando terminou de enviar. Quem recebe nunca fecha.

```go,should_panic
c := make(chan int, 1)
close(c)
c <- 1
```

```figure channel-close
Fechar não apaga o que está no canal; só avisa que não vem mais nada.
```

As regras cabem numa tabela, e ela resolve a maior parte das dúvidas com canais:

| | `nil` | aberto | fechado |
|---|---|---|---|
| enviar | espera para sempre | envia, ou espera uma vaga | pânico |
| receber | espera para sempre | recebe, ou espera um valor | o que sobrou; depois, zero e `false` |
| `close` | pânico | fecha | pânico |

Fechar é opcional. Um canal esquecido aberto não segura recurso nenhum, e o coletor de lixo o recolhe como qualquer valor. Feche quando alguém do outro lado precisa saber que acabou, como o `for range`.

O fechamento também serve de aviso para muitos ao mesmo tempo. Um envio acorda **uma** goroutine; o `close` acorda **todas** as que esperam no canal. Como não há dado para mandar, o canal costuma ser de `struct{}`, um tipo que não ocupa byte nenhum:

```go
largada := make(chan struct{})
var wg sync.WaitGroup
for i := range 3 {
	wg.Go(func() {
		<-largada
		fmt.Println("corredor", i, "saiu")
	})
}
fmt.Println("todos prontos")
close(largada)
wg.Wait()
```

A linha `todos prontos` sai sempre primeiro, e as três outras, em qualquer ordem. O `WaitGroup`, que segura a `main` até as três terminarem, aparece daqui a três seções.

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

Um `chan int` comum se converte sozinho para qualquer uma das duas direções na chamada. O caminho de volta não existe: quem recebeu só a ponta de envio não consegue ler. O compilador também recusa o `close` num canal só de recebimento, e com isso a regra de que quem recebe não fecha deixa de depender da memória de alguém.

## select

O `select` espera vários canais de uma vez e segue pelo primeiro que ficar pronto. Se vários já estiverem prontos, ele **sorteia** um. O sorteio é de propósito: se valesse a ordem dos casos, um canal sempre cheio no topo deixaria os de baixo sem vez.

```figure select-ready
Ligue os canais e rode o `select`: vence um dos prontos, sorteado.
```

Com `time.After`, que devolve um canal que recebe um valor depois de um tempo, o `select` vira um prazo:

```go
lento := make(chan string, 1)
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

O buffer de 1 em `lento` evita um vazamento. Depois da desistência, ninguém mais lê o canal: sem o buffer, a goroutine ficaria presa no envio para sempre; com ele, a resposta cabe, e a goroutine termina.

```figure goroutine-leak
Ninguém mais lê o canal: sem o buffer, a goroutine fica presa para sempre.
```

Num servidor, isso aparece como memória que só sobe. O número de goroutines vivas, que `runtime.NumGoroutine()` devolve, é o primeiro lugar para olhar, e desde o Go 1.27 o pacote de perfis tem um relatório só para goroutines presas, o `goroutineleak`.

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

O canal `nil`, que até aqui era só uma armadilha, tem uso no `select`: como ele nunca fica pronto, o caso dele fica **desligado**. É assim que se leem dois canais até os dois fecharem. Um canal fechado está sempre pronto, e sem o `a = nil` o laço ficaria recebendo zeros dele:

```go
a, b := make(chan int), make(chan int)
go func() { a <- 1; a <- 2; close(a) }()
go func() { b <- 10; close(b) }()

soma := 0
for a != nil || b != nil {
	select {
	case v, ok := <-a:
		if !ok {
			a = nil
			continue
		}
		soma += v
	case v, ok := <-b:
		if !ok {
			b = nil
			continue
		}
		soma += v
	}
}
fmt.Println(soma)
```

## Esperar várias goroutines

Para esperar um grupo de goroutines terminar, o pacote `sync` tem o `WaitGroup`. Ele é um contador: o método `Go` soma 1 e dispara uma função numa goroutine, cada uma que termina tira 1, e o `Wait` espera o zero.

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

Cada goroutine escreve numa posição diferente da slice, então não há disputa.

O método `Go` chegou no Go 1.25. Em código mais antigo, o mesmo é feito com `wg.Add(1)` antes de cada `go` e `defer wg.Done()` no começo da goroutine. O lugar do `Add` importa: dentro da goroutine, ele pode rodar depois do `Wait`, que encontra o contador em zero e não espera ninguém.

```figure waitgroup-counter
O `Wait` só passa quando o contador chega a zero. Veja por que o `Add` vem antes do `go`.
```

Cuidado com o pânico: numa goroutine, ele derruba o programa inteiro, e um `recover` na função que a disparou não o pega. Só um `defer` dentro da própria goroutine pegaria.

```go,should_panic
defer func() { fmt.Println("recover:", recover()) }()
go func() { panic("deu ruim") }()
time.Sleep(50 * time.Millisecond)
```

Quando várias goroutines escrevem **no mesmo** lugar, é preciso mais do que esperar: esse é o assunto do capítulo de mutexes.

## O que um canal garante

No exemplo do `WaitGroup`, a `main` lê `resultados` sem trava nenhuma. Por que ela pode confiar no que lê? A pergunta não é boba: cada núcleo tem o seu cache, e o compilador pode trocar escritas de lugar. Sem uma regra, uma goroutine poderia ver o que a outra escreveu fora de ordem, ou não ver.

A regra se chama **acontece antes**, e está no modelo de memória do Go. Tudo que uma goroutine fez antes de um envio está visível para quem recebeu aquele valor. O mesmo vale em outros três encontros:

| o que uma goroutine fez antes de… | está visível para quem… |
|---|---|
| enviar um valor | recebeu esse valor |
| fechar o canal | descobriu que ele fechou |
| terminar, dentro do `wg.Go`, ou chamar `Done` | passou do `Wait` |
| soltar uma trava | pegou a mesma trava depois |

Então um canal entrega duas coisas: o valor, e a certeza sobre tudo que veio antes dele. No exemplo abaixo, a frase não passa pelo canal, e mesmo assim a `main` a lê com segurança:

```go
var frase string
pronto := make(chan struct{})
go func() {
	frase = "olá"
	close(pronto)
}()
<-pronto
fmt.Println(frase)
```

O tempo não está na tabela. Dormir 100 milissegundos parece mais que suficiente para a goroutine escrever, e quase sempre é, mas nada liga a escrita de uma à leitura da outra. Isso é uma **corrida de dados**, e o detector do Go a acusa mesmo quando a saída vem certa:

```go,corrida
x := 0
go func() { x = 1 }()
time.Sleep(100 * time.Millisecond)
fmt.Println(x)
```

O próximo capítulo mostra o que uma corrida estraga e como usar esse detector.

## Como as goroutines rodam

O sistema operacional só conhece threads, e cada uma ocupa muito mais que 2 KB. O Go põe as goroutines em cima delas com três peças. A **goroutine** guarda a pilha e o ponto em que parou. A **thread** é quem executa. Entre as duas há uma **vaga**, chamada P no código do Go: para rodar código Go, a thread precisa ocupar uma vaga, e cada vaga tem a sua fila de goroutines prontas.

O número de vagas é o `GOMAXPROCS`, em geral um por núcleo. É ele que diz quantas goroutines rodam no mesmo instante; as outras esperam na fila ou estão paradas.

```figure goroutine-scheduler
Muitas goroutines, poucas vagas: quem espera um canal sai da vaga para outra entrar.
```

Três regras fazem isso render. Quem espera um canal, uma trava ou o `Wait` sai da vaga **sem levar a thread**, e a próxima da fila entra; a troca não passa pelo sistema operacional. Uma vaga sem trabalho pega metade da fila de outra. E quem faz conta sem parar é interrompido depois de uns 10 milissegundos, para as outras andarem.

A espera por rede funciona do mesmo jeito: a goroutine para, e o runtime a acorda quando os dados chegam. Já a leitura de um arquivo no disco pode prender a thread, e nesse caso a vaga passa para outra thread. Por isso o código de um servidor em Go lê e escreve como se esperasse de verdade, sem funções especiais, e ainda assim atende milhares de conexões com poucas threads.

Isso explica a ordem da primeira seção. A goroutine recém-criada entra na fila da vaga da `main`, e a `main` continua. A última lançada passa à frente das outras, e com `GOMAXPROCS=1` cinco goroutines que imprimem o próprio número costumam sair `4 0 1 2 3`. É um detalhe de hoje, e pode mudar na próxima versão: a única ordem com que se pode contar é a que um canal, uma trava ou um `Wait` garantem.
