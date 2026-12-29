## Um programa dentro do seu

Compile um `Hello, World` e o arquivo sai com mais de 2 MB. O seu código ocupa quase nada disso. O resto é a parte da biblioteca padrão que você usou e o **runtime**: um código em Go que vai dentro de todo executável e trabalha enquanto o seu programa roda.

Ele não é uma máquina virtual. O seu código já virou instruções do processador, e nada o interpreta. O runtime cuida do que a linguagem promete e o hardware não dá: distribui as goroutines entre os núcleos (o capítulo de canais mostrou como), faz as pilhas crescerem, entrega memória do heap e descobre quando ela pode ser reaproveitada.

Nada disso exige que você faça alguma coisa. Este guia serve para quando o programa usa mais memória do que devia, ou passa tempo demais coletando lixo, e você precisa saber onde olhar.

## A pilha que cresce

Cada goroutine tem a sua pilha. Em C, a de uma thread costuma ser reservada inteira na criação, com 1 a 8 MB. Se o Go fizesse o mesmo, cem mil goroutines pediriam centenas de gigabytes de endereços. Ele começa com **2 KB** e aumenta conforme a necessidade.

O mecanismo é direto. No começo de quase toda função há uma conferência: cabe mais um quadro? Se não cabe, o runtime reserva uma pilha com o **dobro** do tamanho, copia a antiga para lá, corrige os ponteiros que apontavam para dentro dela e continua de onde parou. Copiar custa caro uma vez, mas como o tamanho dobra, dez cópias bastam para ir de 2 KB a 2 MB.

Por isso uma recursão funda, que em outras linguagens derruba o programa, funciona:

```go
func Fundo(n int) int {
	if n == 0 {
		return 0
	}
	return 1 + Fundo(n-1)
}

fmt.Println(Fundo(1_000_000))
```

O limite existe: 1 GB por goroutine, num sistema de 64 bits. Uma recursão que não para chega lá em um segundo ou dois, e o programa morre com `fatal error: stack overflow`, que nem o `recover` segura. Se você vir essa mensagem, falta o caso que encerra a recursão.

## De onde sai a memória do heap

O capítulo de ponteiros mostrou quando uma variável vai para o heap. Falta dizer o que acontece ali. Pedir memória ao sistema operacional a cada `&Ponto{}` seria lento. O runtime pede pedaços grandes e os divide em casas de tamanhos fixos: 8 bytes, 16, 24, 32, 48, 64, e assim por diante, cerca de setenta medidas até 32 KB. Um objeto vai para a menor casa em que cabe.

A sobra se perde. Um array de 33 bytes ocupa uma casa de 48, como você pode medir:

```go
package main

import (
	"fmt"
	"runtime"
)

var fora *[33]byte

func main() {
	var antes, depois runtime.MemStats
	runtime.ReadMemStats(&antes)
	for range 1000 {
		fora = new([33]byte)
	}
	runtime.ReadMemStats(&depois)
	fmt.Println((depois.TotalAlloc-antes.TotalAlloc)/1000, "bytes cada um")
}
```

Cada núcleo tem o seu estoque de casas livres, e por isso duas goroutines alocam ao mesmo tempo sem disputar uma trava. Pegar uma casa leva poucos nanossegundos. O custo que pesa vem depois: alguém tem de descobrir que ela ficou vaga.

## Achar o lixo

Em Go não existe `free`. Quem descobre o que já não serve é o **coletor de lixo**, e ele não tem como saber se você *vai* usar um objeto. Pergunta outra coisa: o programa ainda **consegue chegar** nele? Se nenhum caminho de ponteiros leva a um objeto, nenhuma linha de código pode mais usá-lo.

O coletor começa pelas **raízes**, o que o programa alcança direto: as variáveis das pilhas e as variáveis de pacote. Dali ele segue os ponteiros, objeto por objeto, e marca o que encontra. Três cores dizem em que pé cada um está: branco para quem não foi alcançado, cinza para quem foi, mas ainda tem ponteiros por seguir, e preto para quem já foi percorrido. Quando os cinzas acabam, os brancos são lixo:

```figure gc-mark-sweep
O coletor segue as setas desde as raízes. O que ele não alcança é lixo.
```

Corte uma seta e rode de novo. Repare no par `H` e `I`: eles se apontam em círculo, e mesmo assim são lixo. Uma linguagem que só contasse quantos ponteiros chegam a cada objeto nunca os soltaria, porque a conta de cada um não chega a zero.

A segunda fase é a **varredura**: as casas não marcadas voltam ao estoque. Os objetos vivos não saem do lugar, e por isso o endereço de uma variável no heap nunca muda. O preço é que as casas livres ficam espalhadas entre as ocupadas, e é para isso que servem os tamanhos fixos: qualquer casa vaga serve para o próximo objeto da mesma medida.

Quase tudo isso acontece **enquanto o seu programa roda**, em cerca de um quarto dos núcleos. O programa pode mudar um ponteiro no meio da marcação e esconder um objeto do coletor; para isso não acontecer, durante a marcação cada escrita de ponteiro também avisa o coletor. O programa só para de verdade em dois instantes, no início e no fim. Num M4 Pro, com 68 MB vivos em três milhões de objetos, cada parada levou menos de 0,05 milissegundo.

Desde o Go 1.26, o coletor padrão usa um método chamado *Green Tea*. As cores e as raízes são as mesmas. Muda a ordem do percurso: em vez de pular de objeto em objeto pela memória, ele junta os que moram perto e os percorre de uma vez, o que aproveita melhor o cache do processador.

## Quando coletar

Uma coleta custa o que está **vivo**, porque é isso que se percorre. O que morreu não custa quase nada. Daí sai o único botão que importa: se o coletor roda com menos frequência, cada volta custa o mesmo e recolhe mais. O preço é o lixo que se acumula no intervalo.

O `GOGC` escolhe o ponto entre os dois. Ele diz quanto o heap pode crescer antes da próxima coleta, em porcentagem do que o coletor precisa percorrer, e vale 100 se você não disser nada:

```
alvo = vivo + (vivo + raízes) × GOGC / 100
```

Com 8 MB vivos, 1 MB de pilhas e 1 MB de variáveis globais, o alvo é 8 + (8 + 2) × 100% = **18 MB**. O programa aloca 10 MB, a coleta roda, o heap volta a 8, e tudo recomeça. Com `GOGC=200`, o alvo sobe para 28 MB, e as coletas caem pela metade.

```figure gc-pacing
Mais memória, menos coletas. O `GOGC` escolhe o ponto.
```

O ponto fraco aparece quando o vivo cresce de repente. Um programa com 600 MB vivos vai até 1,2 GB, e num contêiner de 1 GB o sistema o mata. O `GOMEMLIMIT`, desde o Go 1.19, põe um teto na memória toda do runtime: perto dele, o coletor roda mais cedo do que o `GOGC` mandaria.

O teto é uma meta, e não uma garantia. Se quase tudo o que cabe nele está vivo, não há o que recolher, e coletar sem parar só travaria o programa. O runtime limita o coletor a cerca de metade da CPU e deixa a memória passar. Um limite um pouco abaixo da memória do contêiner é um bom uso; um limite apertado demais esconde um programa que precisa de mais memória.

Os dois são variáveis de ambiente, sem recompilar nada: `GOGC=200 GOMEMLIMIT=900MiB ./servidor`.

## O que ainda vaza

O coletor solta o que é inalcançável. O que você ainda alcança, mas não usa mais, fica para sempre. Os três casos de quase todo vazamento em Go:

- **Uma coleção que só cresce.** Um mapa de pacote que guarda uma resposta por usuário e nunca apaga nenhuma. É uma raiz, e tudo o que está nele está vivo.
- **Uma goroutine presa.** Ela espera um canal que ninguém fecha, e a pilha dela também é raiz: tudo o que as variáveis dela apontam fica junto.
- **Um pedaço que segura o todo.** Uma slice aponta para o array inteiro, e não só para a parte que mostra. O mesmo vale para um pedaço de texto.

O terceiro é o que mais surpreende. Aqui, guardar 16 bytes de cada arquivo mantém os arquivos inteiros na memória:

```go
package main

import (
	"fmt"
	"runtime"
	"slices"
)

func vivo() uint64 {
	runtime.GC()
	var m runtime.MemStats
	runtime.ReadMemStats(&m)
	return m.HeapAlloc >> 20
}

func main() {
	var guardados [][]byte
	for range 100 {
		arquivo := make([]byte, 1<<20)
		guardados = append(guardados, arquivo[:16])
	}
	fmt.Println(vivo() >= 100)

	for i, g := range guardados {
		guardados[i] = slices.Clone(g)
	}
	fmt.Println(vivo() < 10)
	runtime.KeepAlive(guardados)
}
```

O primeiro `true` diz que há mais de 100 MB vivos por causa de 1.600 bytes. Depois do `slices.Clone`, cada pedaço tem o seu próprio array, e os arquivos vão embora. Para textos, existe o `strings.Clone`.

## Medir antes de mexer

A memória que você não aloca não precisa ser coletada. Antes de mexer no `GOGC`, veja se o programa aloca à toa, e meça em vez de adivinhar. O `testing.AllocsPerRun` conta as alocações de uma função, e funciona até fora de um teste:

```go
package main

import (
	"fmt"
	"strings"
	"testing"
)

var partes = strings.Fields(strings.Repeat("go ", 200))
var saida string

func main() {
	somando := testing.AllocsPerRun(100, func() {
		texto := ""
		for _, p := range partes {
			texto += p
		}
		saida = texto
	})
	construindo := testing.AllocsPerRun(100, func() {
		var b strings.Builder
		b.Grow(400)
		for _, p := range partes {
			b.WriteString(p)
		}
		saida = b.String()
	})
	fmt.Println(somando, construindo)
}
```

Somar textos cria um novo a cada volta, e o anterior vira lixo. O `Builder` com o tamanho reservado aloca uma vez. As mesmas duas ideias resolvem a maioria dos casos: reservar o tamanho quando ele é conhecido, com `make([]T, 0, n)` ou `Grow`, e reaproveitar uma área de trabalho em vez de criar outra a cada volta do laço.

Para ver o coletor trabalhando num programa seu, rode-o com `GODEBUG=gctrace=1`. Sai uma linha por coleta:

```
gc 22 @0.035s 5%: 0.013+0.92+0.017 ms clock, …, 10->12->6 MB, 12 MB goal, …
```

É a 22ª coleta, aos 35 milissegundos, e o coletor gastou até ali 5% da CPU. O heap estava em 10 MB quando ela começou e em 12 quando acabou, e 6 estavam vivos. O alvo era de 12 MB, que é a conta da seção anterior. Se a porcentagem é baixa, o coletor não é o seu problema, e o tempo está em outro lugar.

```cola
GOGC=200              menos coletas, mais memória
GOGC=off              só coleta perto do GOMEMLIMIT
GOMEMLIMIT=900MiB     teto para a memória do runtime
GODEBUG=gctrace=1     uma linha por coleta
runtime.GC()          uma coleta agora (em testes e medições)
runtime.ReadMemStats  o que está alocado, e quanto já foi
go test -benchmem     bytes e alocações por operação
testing.AllocsPerRun  alocações de uma função
go build -gcflags=-m  o que vai para o heap, e por quê
slices.Clone          solta o array grande de um pedaço
strings.Clone         o mesmo, para um texto
```
