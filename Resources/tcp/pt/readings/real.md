## O que ficou de fora

A pilha que você escreve entrega bytes íntegros e em ordem, e isso é o coração do TCP. O TCP do seu computador faz bem mais, quase sempre para não afogar a rede ou não perder tempo à toa. Este capítulo compara cada peça que falta com o que a rede de bolso faz. O seguinte sai da pilha e olha o caminho entre as duas pontas.

## Controle de congestionamento

A janela do receptor protege quem recebe, mas a rede do meio também enche. O capítulo anterior mostrou a peça que falta: o `cwnd`, uma segunda janela, que o emissor calcula sozinho e corta ao primeiro sinal de perda. O seu `TCPSender` só respeita o `rwnd`. Se todos fizessem o mesmo, os roteadores viveriam com a fila cheia, como a internet de 1986.

## Checksum

Um bit pode virar no cabo, na memória de um roteador ou por um defeito de driver, e um `500` chega como `508` sem que nada pareça errado. Contra isso o TCP leva um **checksum**, um número de 16 bits calculado a partir do cabeçalho, dos dados e de um pseudocabeçalho com os endereços IP de origem e destino. Quem recebe refaz a conta e descarta o segmento se ela não bate. Para o emissor é como se ele tivesse se perdido, e a retransmissão cuida do resto.

A conta é uma soma. O emissor deixa zero no campo do checksum, corta tudo em palavras de 16 bits e as soma; o que passa de 16 bits, o vai-um, é somado de volta embaixo. Por fim ele vira todos os bits do resultado. No cabeçalho IP do SYN de ana, a soma dá `196E2`, vira `96E3` com o vai-um de volta, e o checksum é `691C`. Quem recebe soma as mesmas palavras com o checksum junto, e só há uma resposta certa: `FFFF`, porque um número somado ao seu avesso dá todos os bits em 1.

```figure internet-checksum
A soma de 16 bits do cabeçalho IP do SYN. Vire um bit e ela acusa; troque duas palavras de lugar e ela não percebe.
```

A soma é barata e fraca. Ela não enxerga a ordem das palavras nem dois erros que se compensam, e um estrago aleatório passa uma vez em 65.536. Por isso ela não trabalha sozinha: o Ethernet tem um CRC do quadro inteiro, bem mais forte, e o TLS confere cada pedaço com uma chave que só as duas pontas têm. O CRC, porém, é refeito a cada enlace, e não vê o bit que virou dentro do roteador, entre um enlace e o outro. O checksum do TCP é o que vale de ponta a ponta.

O IPv4 tem o seu, que cobre só o próprio cabeçalho, e cada roteador precisa refazê-lo porque tirou 1 do TTL. O IPv6 abriu mão dele. Na rede de bolso os cabeçalhos são objetos e o fio nunca troca um bit: ele só perde quadros inteiros.

## MSS e Nagle

O **MSS** é o maior pedaço de dados que cabe num segmento. Cada lado anuncia o seu no SYN, e numa rede Ethernet ele costuma ser 1.460 bytes. Aqui ele é fixo: `MAX_PAYLOAD_SIZE`, 1.000.

O algoritmo de **Nagle** cuida do caso oposto: o programa que escreve aos poucos, um byte por tecla. Um segmento por byte gastaria 40 bytes de cabeçalho por byte de dados. Enquanto houver dados sem ack, o emissor segura os pedaços pequenos e junta tudo num segmento só, que sai quando o ack chega ou quando o acumulado completa um MSS. O emissor desta pilha manda o que tiver a cada `push`: no teste “O ack do SYN abre a janela”, o `world` sai sozinho, com o `hello` ainda no ar.

Do outro lado existe uma economia parecida, o **ack atrasado**. Um ack sozinho também gasta 40 bytes, e a aplicação que acabou de receber um pedido deve responder logo. Então o receptor espera um pouco, para o ack ir de carona na resposta. A RFC 9293 exige que a espera fique abaixo de 500 ms; no Linux ela começa em 40.

Cada economia é boa sozinha, e as duas juntas travam. Suponha que o programa em ana escreva um pedido em dois pedaços, com 1 ms entre eles, e só então espere a resposta. O Nagle segura o segundo pedaço até vir o ack do primeiro. web segura o ack do primeiro até ter algo a dizer, e não tem, porque falta o segundo pedaço. Nada anda até o temporizador do ack vencer.

```figure nagle-delayed-ack
Pedaços pequenos escritos em seguida. Ligue o Nagle e o ack atrasado: sozinhos economizam pacotes, juntos esperam um pelo outro.
```

Sem o Nagle, web tem o pedido em 22 ms; com os dois, em 103, quase cinco vezes mais, sem que nada tenha se perdido. A saída certa é não escrever aos pedaços: monte o pedido inteiro e faça um `write` só. A outra é desligar o Nagle com `TCP_NODELAY`, como fazem os jogos. Em Go, toda conexão TCP já nasce assim.

## Medir a ida e volta

Nenhum RTO fixo serve para todos os caminhos. Um segundo é uma eternidade entre ana e web, a 42 ms uma da outra; 10 ms fariam ana retransmitir tudo à toa, porque nenhum ack volta tão cedo. Um TCP de verdade mede quanto tempo cada segmento leva até o ack voltar, a amostra *R*, e a RFC 6298 diz como transformar essas amostras num RTO. Ela guarda duas médias: o **SRTT**, a ida e volta suavizada, e o **RTTVAR**, o quanto ela costuma variar.

```ts
// primeira amostra R
SRTT = R;
RTTVAR = R / 2;

// cada amostra nova R
RTTVAR = 3/4 * RTTVAR + 1/4 * Math.abs(SRTT - R);
SRTT = 7/8 * SRTT + 1/8 * R;

// depois de cada uma
RTO = SRTT + 4 * RTTVAR;
```

Com os 42 ms de ida e volta entre ana e web, a primeira amostra dá um RTO de 126 ms. Se as seguintes vierem iguais, a variação encolhe, e o RTO desce em direção aos 42. A folga entre os dois é a parte da variação, e ela pesa quatro vezes: num caminho estável a espera pode ser curta, e num caminho que oscila ela precisa cobrir a oscilação.

```figure rto-estimator
Arraste as amostras: o RTO segue a média mais quatro vezes a variação. Uma amostra acima da curva é uma retransmissão à toa.
```

Na figura, a fila de um roteador enche e a ida e volta salta de 42 para 120 ms. O RTO tinha descido a 77, e o segmento é reenviado sem ter se perdido. É contra esse susto que existe um mínimo. A RFC recomenda arredondar para 1 s qualquer valor abaixo disso. O Linux usa 200 ms, e de outro jeito: o mínimo vale para o termo da variação, e não para o total. O RTO dele é `SRTT + max(200 ms, 4 × RTTVAR)`, uns 242 ms entre ana e web.

A amostra de um segmento retransmitido fica fora da conta, porque não dá para saber se o ack respondeu à primeira cópia ou à segunda. É o algoritmo de **Karn**, e ele traz um problema: sem amostras, o RTO nunca aprenderia que o caminho ficou mais lento. Quem resolve é a dobra do capítulo sobre perda. O RTO dobrado continua valendo até um segmento passar de primeira e render uma amostra limpa.

A mesma RFC reinicia o temporizador a cada ack que reconhece dados novos, mesmo que cubra só parte de um segmento; o emissor desta pilha, como o do CS 144, só o reinicia quando o ack cobre um segmento inteiro.

## TIME_WAIT

O último ack de uma conexão não tem ack. Quem o manda nunca fica sabendo se ele chegou, e por isso quem fecha primeiro não esquece a conexão: fica em **TIME_WAIT** por duas vezes o tempo máximo de vida de um segmento na rede. No Linux são 60 s ao todo.

Há dois motivos. Se o último ack se perder, o outro lado retransmite o FIN, e alguém precisa estar lá para responder de novo. E os segmentos atrasados desta conexão precisam morrer antes que uma conexão nova, com os mesmos endereços e portas, os confunda com os seus.

```figure time-wait
O último ack não tem ack. Perca-o e veja o que o TIME_WAIT salva.
```

A espera tem um preço para quem abre e fecha muitas conexões curtas. Cada uma prende uma porta de saída por um minuto, e o Linux tem 28.232 delas por padrão, de 32768 a 60999. Para um mesmo servidor, isso dá no máximo 470 conexões novas por segundo; a seguinte não acha porta livre. É mais um motivo para usar a mesma conexão para vários pedidos, como faz o HTTP/1.1.

No Handshake, ana fecha primeiro: depois do `ack 2`, ela ficaria um minuto em TIME_WAIT. A rede de bolso pula essa etapa.

## Opções do cabeçalho

O cabeçalho TCP tem espaço para até 40 bytes de opções, quase todas combinadas no SYN. O MSS é uma delas; outras três fazem diferença.

- **Window scaling**: o campo da janela tem 16 bits e anuncia no máximo 65.535 bytes. Num caminho rápido e longo isso é pouco: a 1 Gbit/s com 100 ms de ida e volta, cabem 12,5 MB no ar. A opção multiplica a janela por uma potência de 2, até 2¹⁴, e leva o limite a cerca de 1 GiB.
- **Timestamps**: cada segmento leva o horário de quem mandou, e o ack o devolve. Assim dá para medir a ida e volta em todo ack, até no de uma retransmissão. Os horários também ajudam a descartar segmentos velhos quando o número de sequência dá a volta, o que a 10 Gbit/s acontece em menos de 4 s.
- **SACK**: o ack cumulativo só diz onde começa o primeiro buraco. Com SACK, o receptor também lista os blocos que chegaram depois dele. Na Perda no meio, web diria “falta o 1001, mas já tenho de 2001 a 3000”, e ana saberia que basta retransmitir um segmento.

## Para ver

Abra a Rede de bolso no cenário Perda no meio e veja onde um TCP de verdade agiria diferente: o segundo de espera, que com o RTO medido cairia para uns 242 ms no Linux, e o ack repetido, que com SACK já diria que o 2001 chegou.

Duas contas deste capítulo são peças para você escrever: `internetChecksum` abre os Protocolos em bytes, e `RTTEstimator` é opcional, no fim da barra lateral.
