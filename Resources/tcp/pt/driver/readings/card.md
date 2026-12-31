
## Abaixo da última camada

As camadas da pilha acabam no Ethernet, e o Ethernet acaba numa lista de bytes. Alguém ainda precisa pôr essa lista no cabo. Esse alguém é a **placa de rede**, que é um pequeno computador com processador próprio, e quem fala com ela é o **driver**.

Os dois não dividem funções, e um não pode chamar o outro. O que dividem é memória. A placa lê e escreve na memória do computador sozinha, enquanto o processador faz outra coisa, e isso se chama **DMA**, acesso direto à memória. A conversa inteira é sobre quem pode mexer em qual pedaço de memória em cada momento.

Neste curso a placa é simulada, e o driver que você escreve roda contra ela dentro do app. A placa tem o tempo dela, as filas dela e os defeitos dela, e segue o desenho do **virtio-net**, a placa que as máquinas virtuais enxergam.

## O anel

Entre os dois há um array de **vagas**, usado em círculo. Cada vaga tem um buffer, um tamanho e um dono. O driver enche uma vaga e muda o dono para a placa. A placa usa o buffer e muda de volta.

```figure descriptor-ring
Um anel de envio com quatro vagas. Faça o papel do driver e o da placa, uma jogada por vez, e veja o que cada um pode fazer.
```

Cada lado só escreve nas vagas que são suas, então nenhuma trava é necessária. O que é necessário é ordem: o dono é a última coisa a mudar, porque naquele instante o outro lado já pode estar lendo.

O anel deste curso é mais simples que o da especificação. No virtio as vagas, a lista do que foi entregue e a lista do que foi devolvido são três arrays separados, e a placa pode devolver buffers fora de ordem. A ideia, um dono por vez e um campo que passa a vez, é a mesma, e muitas placas de verdade usam um array só, com um bit de dono, como aqui.

## Enviar

Para enviar, o driver entrega o quadro e **toca a campainha**: escreve num endereço que a placa vigia. A função volta antes de qualquer coisa ter saído. O buffer ainda está sendo lido, e só fica livre quando a placa o devolve.

Então o anel enche. A memória entrega quadros mais depressa do que qualquer cabo os leva, e com quatro vagas bastam quatro quadros. O driver não tem onde guardar o quinto, e nem deve: ele avisa a camada de cima para parar, e avisa de novo quando há lugar. Os quadros esperam numa fila mais acima, onde ainda dá para escolher qual vai primeiro.

## Receber

Receber é mais estranho, porque ninguém avisa antes de um quadro chegar. Quando ele está na porta não há tempo de pedir memória. Por isso o driver entrega buffers **vazios** antes, e a placa os enche.

Um quadro que não encontra buffer vazio se perde. A placa conta mais um descarte e segue, e nenhuma camada de cima recebe aviso. A fila de buffers vazios é o que dá ao computador tempo de estar ocupado com outra coisa: com 8 buffers ele pode se atrasar 8 quadros.

A placa diz quantos bytes escreveu. Esse número merece a mesma desconfiança de qualquer dado que vem de fora, porque um defeito na placa, ou uma placa mal-intencionada numa máquina virtual, vira uma leitura fora do buffer. Em C isso é uma falha de segurança. Aqui seria um quadro com sobras de outro.

## Ligar

Antes de tudo isso a placa precisa ser ligada. Ela pode ser mais nova ou mais velha que o driver, então os dois trocam listas de bits: a placa mostra o que sabe fazer, o driver responde com o que entende, e a placa confirma. Só então vale a pena ler as configurações. A ordem é fixa, e cada passo deixa um bit ligado no estado da placa, para que quem olha de fora saiba onde parou uma partida que falhou.

