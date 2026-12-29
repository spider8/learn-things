## Dois fluxos, uma conexão

Uma conexão TCP são dois fluxos de bytes independentes, um em cada sentido. ana numera os bytes que manda para web; web numera os que manda para ana. Cada lado tem seu próprio ponto de partida, e o ack que um manda sempre se refere aos números do outro.

Cada segmento leva duas metades: a do emissor (meus bytes, a partir deste número) e a do receptor (do seu fluxo, já tenho tudo até aqui e cabem mais tantos bytes). Por isso o `TCPSender` e o `TCPReceiver` são peças separadas, e a conexão junta as duas no mesmo segmento.

## O começo: SYN

Antes dos dados, cada lado diz ao outro de onde começa a contar: o segmento com **SYN** carrega o número inicial, o **ISN**. O SYN ocupa um número de sequência, o 0 na conta relativa, mesmo sem dados. Assim ele é reconhecido como qualquer byte: o `ack 1` de web quer dizer “recebi o seu 0, espero o 1”.

A abertura usa três mensagens, e esse número tem motivo. Cada lado precisa saber que o outro recebeu o seu ISN. São dois números a mandar e duas confirmações a receber; a confirmação de web viaja junto com o SYN dela, e por isso quatro viram três. É o **handshake de três vias**.

Com duas mensagens, web daria a conexão por aberta assim que respondesse. O que quebra isso é um SYN **velho**, de uma conexão que já morreu, atrasado em algum canto da rede. web não tem como saber que ele é velho. Ela abriria uma conexão que ninguém pediu, com um número que ana não reconhece. A terceira mensagem é onde ana diz “esse número é meu” ou, com um RST, “não é”. A regra que sai daí vale para os dois lados: ninguém considera a conexão aberta sem ter visto o próprio SYN confirmado.

```figure handshake-segments
A abertura e o fim da conexão, com o estado de cada lado. Perca um SYN ou deixe chegar um SYN velho e veja quem percebe.
```

O caso normal é o cenário Handshake, com números relativos, contados a partir do ISN de quem manda. O handshake costuma ser descrito com um terceiro segmento só de ack. Aqui ele vem junto com dados: o programa de ana escreveu os 24 bytes e fechou antes do handshake terminar, então o terceiro segmento leva o ack do SYN de web, os 24 bytes e o FIN, tudo de uma vez.

Perder qualquer uma das três também se resolve. Quem mandou um SYN e não viu o ack manda o mesmo SYN de novo quando o temporizador vence. Como o número é o mesmo, um SYN repetido não abre uma segunda conexão. O último caso da figura é o exemplo da RFC 9293, com os números dela.

## Acks cumulativos

O ack diz o número do **primeiro byte que ainda falta**. Tudo antes dele chegou; nada é dito sobre o que vem depois. Por isso se chama cumulativo.

No Handshake, os 24 bytes de ana ocupam os números 1 a 24 e o FIN ocupa o 25. Quando tudo chega, web responde `ack 26`. O último segmento de ana, `ack 2`, reconhece o SYN de web (0) e o FIN de web (1).

```figure cumulative-ack
Entregue os segmentos na ordem que quiser: o ack só anda quando o buraco do começo se fecha, e aí anda de uma vez.
```

Quem monta o fluxo assim é o `Reassembler`, e quem escreve o ack é o `TCPReceiver`. Repare na janela: ela só encolhe com o que entrou no fluxo e ninguém leu. O que está guardado fora de ordem já cabia dentro dela.

Se um ack se perde, o seguinte cobre tudo o que ele cobria. O problema aparece quando um segmento do meio some. No cenário Perda no meio, web recebe os bytes 1 a 1000, perde os 1001 a 2000 e recebe os 2001 a 3000. Os dois acks que ela manda dizem `1001`: o segundo não consegue contar que os bytes de 2001 em diante já estão lá. Quando a retransmissão chega, o ack pula direto para `3002`.

## Números no fio: o ISN e a volta em 2³²

No cabeçalho, o número de sequência tem 32 bits. Ele começa no ISN, soma 1 para cada byte, e quando passa de 2³² − 1 volta para 0. Começar sempre do zero seria perigoso: um segmento atrasado de uma conexão antiga, com as mesmas portas, poderia ser aceito por uma conexão nova, e um atacante que adivinha o número esperado consegue forjar segmentos.

A RFC 9293 trata os dois perigos com duas parcelas: `ISN = relógio + F(endereços e portas dos dois lados, segredo)`. O relógio avança um a cada 4 microssegundos e leva umas 4,55 horas para dar a volta, então o número de uma conexão nova já está longe do que os segmentos velhos carregam. A função F mistura uma chave que só a máquina conhece, e um estranho não consegue adivinhar o resultado. Um número só sorteado resolveria o segundo problema, mas não garantiria o primeiro.

A rede de bolso precisa dar o mesmo resultado em toda execução, então os ISNs são fixos: na primeira conexão de cada cenário, ana começa em 4294966796, bia em 3000000000 e web em 1204555300. O de ana está a 500 de 2³² de propósito, para a volta aparecer logo.

No cenário Perda no meio, o segmento que se perde é o do absoluto 1001, e no fio ele sai com `seqno 501`. Ele sai logo depois de um segmento com `seqno 4294966797`, quatro bilhões acima.

Dentro da pilha, é muito mais fácil trabalhar com o número **absoluto**: começa em 0 no SYN e nunca dá a volta. `wrap` leva o absoluto para o fio; `unwrap` faz o caminho contrário. O `seqno 501` pode ser o absoluto 1001, ou 1001 mais 2³², ou mais duas voltas.

```figure seqno-wrap
O número do fio é o mesmo em toda volta. Arraste a referência: o `unwrap` escolhe a volta mais perto dela, e a troca acontece a meia volta. O anel está fora de escala; a reta, em escala.
```

O certo é o mais próximo de onde a conversa está, que o `unwrap` recebe como referência (*checkpoint*). Não há dúvida porque nada chega de muito longe: a janela limita a distância a 65.535 bytes aqui, e a 1 GiB no TCP com escala de janela, sempre menos que meia volta (2 GiB).

A velocidade da rede não entra nessa conta. Uma volta são 4 GiB, que a 1 Gbit/s passam em uns 34 s e a 100 Gbit/s em 0,34 s, e o `unwrap` acerta nos dois casos. O tempo da volta importa para outro problema: um segmento atrasado uma volta inteira cairia de novo dentro da janela. O TCP real se protege disso com um carimbo de tempo em cada segmento, o PAWS da RFC 7323.

## O fim: FIN

O **FIN** fecha um sentido só. Quando ana manda o FIN, ela diz “não mando mais nada”, mas continua recebendo o que web tiver para mandar. Como o SYN, o FIN ocupa um número de sequência para poder ser reconhecido e retransmitido.

A conexão termina quando os dois lados mandaram FIN e os dois FINs foram reconhecidos. No Handshake, web lê os 24 bytes, vê que o fluxo de entrada terminou, fecha o seu lado e manda o próprio FIN. O `ack 2` de ana fecha a conta.

Cada ponta precisa lembrar em que ponto dessa história está, e o que ela lembra é o **estado** da conexão. Só três coisas mudam o estado: o programa pede algo, chega um segmento, ou passa um tempo.

| Estado | O que esta ponta espera | O que a tira dali |
|---|---|---|
| LISTEN | um SYN de qualquer um | chega SYN: manda SYN+ACK |
| SYN_SENT | a confirmação do seu SYN | chega SYN+ACK: manda ack |
| SYN_RCVD | a confirmação do seu SYN | chega o ack |
| ESTABLISHED | dados, ou o fim | o programa fecha, ou chega FIN |
| FIN_WAIT_1 | o ack do seu FIN | chega o ack, ou o FIN do outro |
| FIN_WAIT_2 | o FIN do outro | chega FIN: manda ack |
| CLOSING | o ack do seu FIN, com o do outro já recebido | chega o ack |
| CLOSE_WAIT | o próprio programa fechar | o programa fecha: manda FIN |
| LAST_ACK | o ack do seu FIN | chega o ack |
| TIME_WAIT | que tudo o que ainda está no caminho morra | passa um tempo fixo |
| CLOSED | nada | o programa conecta ou escuta |

```figure tcp-state-machine
Os estados de cada ponta. Feche de um lado, dos dois ao mesmo tempo ou aborte, e siga as duas fichas; os tracejados existem no TCP real e não na rede de bolso.
```

Só passa por TIME_WAIT quem manda o FIN primeiro, ou os dois se fecham juntos; o capítulo “O que um TCP real tem a mais” explica para que ele serve. CLOSE_WAIT é o contrário: ali não falta nenhum segmento, falta o programa chamar `close`. Um servidor com milhares de conexões paradas em CLOSE_WAIT tem quase sempre um caminho do código que esqueceu de fechar.

A rede de bolso simplifica o fim. Ela não tem TIME_WAIT, chama de FIN_WAIT tanto o FIN_WAIT_1 quanto o FIN_WAIT_2, e de LAST_ACK o que a RFC chama de CLOSING. ESTABLISHED quase não se vê no Handshake, porque ana manda o FIN junto dos dados; em Janela cheia ela fica nele de 84 a 2.336 ms.

## Meio fechada, abortada e inundada

Como cada FIN fecha um sentido só, uma conexão pode ficar **meio fechada** pelo tempo que quiser. É útil: ana diz “acabei o pedido” e continua lendo a resposta. No sistema operacional isso é o `shutdown(SHUT_WR)`, que manda o FIN sem fechar a leitura.

Existe ainda o jeito brusco, o **RST**. Quem recebe marca erro nos dois fluxos e esquece a conexão, sem esperar nada. Ele sai quando chega um SYN numa porta em que ninguém escuta, quando chega um segmento de uma conexão que a máquina não conhece, ou quando um programa fecha com dados que nunca leu.

O estado também tem custo. Em SYN_RCVD, web já guarda a conexão antes de saber se ana existe. Um atacante manda SYNs com endereços falsos, nunca responde, e a fila de aberturas pela metade enche até web recusar quem é de verdade: é o **SYN flood**. A defesa, o **SYN cookie**, usa a mesma ideia do ISN. web calcula o número dela com uma função secreta dos endereços e não guarda nada. Se o ack voltar com esse número mais um, ele só pode ter vindo de quem recebeu a resposta, e a conexão é criada nessa hora.

## Para ver

Abra a Rede de bolso no cenário Handshake e siga os seis segmentos do caso normal. Depois, em Perda no meio, procure o `seqno 501`, e em Janela cheia veja quanto tempo ana passa em ESTABLISHED.
