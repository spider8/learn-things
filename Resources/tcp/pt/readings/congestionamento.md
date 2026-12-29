## A rede também tem fila

Em outubro de 1986, a ligação entre um laboratório em Berkeley e a universidade ao lado, a menos de 400 metros, caiu de 32 mil bits por segundo para 40. Nenhum fio tinha se rompido. Os emissores viam os acks demorar, concluíam que os segmentos tinham se perdido e mandavam outra cópia para uma rede que já estava cheia. O episódio abre o artigo de Van Jacobson, de 1988, e a correção que ele propôs é o assunto deste capítulo.

Um roteador recebe por enlaces rápidos e muitas vezes entrega por um mais lento. O que chega antes de poder sair espera numa **fila**, e a fila tem tamanho: quando ela enche, o roteador descarta. O enlace mais lento do caminho é o **gargalo**, e é ele que decide quanto a conexão consegue levar.

A figura mostra um caminho em que cabem 20 segmentos por ida e volta, com uma fila de 10 na entrada. Metade das vagas é de dados indo e metade é de acks voltando, porque um segmento conta como em voo até o ack chegar.

```figure bottleneck-queue
Acima do que cabe no caminho, a vazão para de subir e a fila cresce.
```

Até 20 segmentos, mandar mais entrega mais. De 21 a 30, o enlace continua entregando 20 por ida e volta, e os outros só esperam: com 30 em voo, a ida e volta leva 1,5 vez o tempo do caminho vazio. A partir de 31 há descarte. O atraso cresce **antes** de haver perda, e um emissor que só repara em perda descobre tarde.

Na rede de bolso, os enlaces quase sempre só atrasam, e cabe neles qualquer quantidade de quadros ao mesmo tempo. A exceção é o cenário Gargalo: nele a wan leva um quadro a cada 4 ms, e r1 guarda até 10 à espera. ana manda de uma vez a janela inteira do receptor, 32 segmentos, e 21 são descartados. O `TCPSender` conserta um buraco por RTO, e 40.000 bytes que ocupariam o fio por 160 ms levam 22 segundos.

## Duas janelas

A janela que você já conhece é a do receptor, a `rwnd`. Ela vem escrita em cada ack e protege a fila de quem recebe. Ninguém escreve quanto cabe na rede do meio, porque ninguém sabe: isso depende do caminho e de quem mais está usando.

O emissor então mantém uma segunda janela, por conta própria, a de **congestionamento**, ou `cwnd`. Ela nunca aparece no fio. É um palpite sobre quanto a rede aguenta, corrigido o tempo todo pelo que acontece com os segmentos. O que está em voo não passa da menor das duas: `min(cwnd, rwnd)`.

O ritmo sai dos próprios acks. Com a janela cheia, um segmento só pode sair quando um ack libera espaço, e os acks voltam no ritmo em que o gargalo entregou os segmentos anteriores. Jacobson chamou isso de **relógio de acks**: um pacote entra na rede quando outro sai dela.

## Começar devagar

No começo da conexão não há ack nenhum para marcar o ritmo, nem ideia de quanto cabe. O emissor começa com uma janela pequena e a cresce depressa: cada ack soma um segmento. Quem mandou 10 recebe 10 acks e passa a 20, depois a 40. A janela dobra a cada ida e volta, e essa fase se chama **partida lenta** (*slow start*). O nome compara com o que se fazia antes, que era mandar a janela inteira do receptor de uma vez.

A janela inicial era de 1 segmento em 1988. Hoje são 10, pela RFC 6928. Com segmentos de 1.460 bytes, uma página de 100 mil bytes são 69 segmentos, e ela sai em três idas e voltas: 10, 20 e 40. Um enlace dez vezes mais rápido não muda essa conta. Para arquivos pequenos, o que pesa é a ida e volta.

A partida lenta acaba numa perda ou quando a janela chega a um limite, o `ssthresh` (*slow start threshold*). No começo ele não existe: é a primeira perda que lhe dá valor.

## Subir de um em um, cair pela metade

A perda diz que a janela passou do que cabe. O emissor anota metade do que estava em voo no `ssthresh`, com um mínimo de 2 segmentos, desce a janela até ali e muda de atitude: agora soma **um segmento por ida e volta**, e não um por ack. É a **prevenção de congestionamento**. Quando perde de novo, corta pela metade de novo.

No caminho da figura anterior, começando em 1 para caber na conta:

| Idas e voltas | cwnd | ssthresh | O que acontece |
|---|---|---|---|
| 1 a 6 | 1, 2, 4, 8, 16, 32 | nenhum | Partida lenta. Com 32 a fila transborda. |
| 7 a 22 | 16, 17, 18 e assim até 31 | 16 | Um a mais por vez. De 21 em diante a fila cresce, e com 31 transborda. |
| 23 em diante | 15, 16, 17 | 15 | O ciclo recomeça. |

```figure cwnd-sawtooth
A janela de congestionamento, uma ida e volta por vez. Pare onde quiser, provoque uma perda ou um timeout e compare a queda.
```

O desenho em serra não é defeito. O caminho muda, porque outras conexões começam e acabam, e a única forma de saber que sobrou espaço é tentar usá-lo. Diminua a fila na figura e veja o preço: sem ela, cada corte pela metade deixa o caminho ocioso até a janela voltar a subir. O exemplo é idealizado, porque uma conexão real perde vários segmentos quando a partida lenta transborda.

## Quando a perda aparece

O emissor fica sabendo da perda de dois jeitos, e eles não querem dizer a mesma coisa. Três acks repetidos provam que segmentos continuam chegando do outro lado, só que com um buraco. A rede está cheia, mas funciona, e a metade basta. É a retransmissão rápida do capítulo anterior, e por não parar tudo ela se completa com a **recuperação rápida**.

Um timeout é o silêncio. Nada voltou por um RTO inteiro, os acks pararam, e o relógio que dava o ritmo se perdeu. O `ssthresh` ainda vira metade, mas a janela volta a **1 segmento**, e a partida lenta recomeça. Provoque os dois no mesmo ponto da figura e compare quanto do caminho cada um deixa de usar.

A regra tem um furo: ela lê toda perda como fila cheia. Num enlace de rádio ruim, um segmento pode se perder por interferência, e o emissor corta a janela sem motivo. É outra razão para o Wi-Fi retransmitir por conta própria, antes que o TCP perceba.

## Por que é justo

Somar devagar e cortar pela metade tem nome, **AIMD** (*additive increase, multiplicative decrease*), e resolve um problema que não parece ser dela: dividir o enlace. Dois fluxos não se conhecem e não combinam nada. Suponha que um leve 4 segmentos por ida e volta e o outro 24, num enlace de 30.

Enquanto não há perda, os dois somam 1, e a diferença entre eles continua 20. Na perda os dois caem à metade, e a diferença também cai: 10, depois 5, depois 2,5. Se em vez de dividir cada um subtraísse uma quantidade fixa, a diferença nunca mudaria.

```figure aimd-fairness
Dois fluxos no mesmo enlace. Comece de onde quiser: subir junto e cair pela metade leva os dois à divisão igual.
```

A justiça é entre fluxos com a mesma ida e volta. Quem tem ida e volta de 20 ms soma um segmento cinco vezes mais rápido do que quem tem 100 ms, e fica com a maior parte. Ela também é por conexão, e não por pessoa: um programa que abre seis conexões leva seis partes.

## Depois do Reno

O que você viu até aqui é o **Reno**, padronizado na RFC 5681. Ele envelheceu mal em caminhos rápidos e longos. A 1 Gbit/s com 100 ms de ida e volta cabem uns 8.560 segmentos de 1.460 bytes. Depois de uma perda, o Reno precisa de 4.280 idas e voltas para recuperar a metade que cortou, uns 7 minutos, e uma única perda nesse tempo recomeça a conta.

O **CUBIC** (RFC 9438), que Linux, Windows e macOS usam por padrão, corta para 70% em vez de 50% e volta por uma curva cúbica: sobe rápido, fica quase parado perto da janela em que perdeu e só depois arrisca mais. A curva depende do tempo, e não de quantas idas e voltas passaram. No mesmo caminho, ele volta à janela antiga em cerca de 19 segundos.

Os dois só reagem a perda, e por isso enchem qualquer fila que encontram. Quando o roteador tem memória demais, a fila vira atraso: 1 MB parado diante de um enlace de 10 Mbit/s são 0,8 s de espera para todos, sem nada se perder. O problema se chama ***bufferbloat***. Duas saídas são usadas hoje. Com **ECN** (RFC 3168), o roteador marca o datagrama em vez de descartá-lo, e o emissor corta a janela como se tivesse perdido, sem precisar retransmitir. O **BBR**, do Google, não espera a perda: mede a vazão de entrega e a menor ida e volta, e tenta manter em voo só o produto das duas.

## Para ver

Abra a Rede de bolso no cenário Gargalo. Os 21 descartes acontecem todos aos 86 ms, na saída de r1, e depois vem um segundo de silêncio por buraco. A pilha do curso não tem `cwnd`; a peça opcional `CongestionControl`, no fim da barra lateral, é a sua chance de escrevê-la. Quando ela passa nos testes, a conexão a usa, e o mesmo cenário acaba em 5,5 segundos, com 5 perdas.
