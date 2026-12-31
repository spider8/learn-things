<h1 align="center">Redes</h1>

<p align="center"><em>do driver da placa ao HTTP, numa rede de bolso</em></p>

<p align="center"><a href="README.md">English</a> · <strong>Português</strong></p>

<p align="center">
Você escreve, peça por peça, a rede de uns poucos computadores: o driver de uma placa, os pacotes que ela leva e uma pilha TCP/IP.<br>
E vê tudo rodando, um evento de cada vez: anéis de descritores, interrupções, ARP, roteador, perdas, janela deslizante e retransmissão.<br>
Depois escreve por cima dela um servidor HTTP/1.1, da linha de pedido às respostas em chunked e às conexões que ficam abertas.
</p>

<p align="center">
  <img src="https://img.shields.io/badge/macOS-26%2B-black?logo=apple" alt="macOS 26+">
  <img src="https://img.shields.io/badge/Swift-6.2-F05138?logo=swift&logoColor=white" alt="Swift 6.2">
  <img src="https://img.shields.io/badge/SwiftUI-Liquid%20Glass-0A84FF" alt="SwiftUI">
  <img src="https://img.shields.io/badge/TypeScript-JavaScriptCore-3178C6?logo=typescript&logoColor=white" alt="TypeScript no JavaScriptCore">
</p>

Faz parte do [Learn Things](../../../README.pt-BR.md), dez cursos práticos num app de macOS.

![Rede de bolso no cenário Perda no meio: ana, bia, r1 e web no mapa, a lista de eventos embaixo e o estado da conexão de ana no painel](../../screenshots/pt-BR/tcp.png)

## O que tem dentro

- **25 checkpoints com 349 testes**, em quatro partes. **Construa o driver** tem 5 peças e 56 testes: o anel dividido com a placa, ligar a placa, enviar, receber e receber em turnos. **Construa os pacotes** tem 7 peças e 86 testes: o checksum, Ethernet e ARP, IPv4, ping, UDP, DNS e o segmento TCP. **Construa sua pilha** tem 6 peças e 104 testes: a fila de bytes, o reassembler, o receptor, o emissor, a interface de rede com ARP e o roteador. **Construa o HTTP** tem 7 peças e 103 testes que transformam a pilha num servidor web. Você escreve cada peça em TypeScript no próprio app, e cada uma tem uma leitura, dicas e a solução de referência.
- **6 peças opcionais**, com 71 testes: 4 em **Bits e bytes**, um aquecimento em hexadecimal e máscaras, e 2 em **Além do CS 144**, o RTO medido e o controle de congestionamento. Elas não entram no progresso do curso.
- **Caminho completo:** uma troca do computador de `ana`, da aplicação ao cabo e de volta, por todas as camadas e pelos dois anéis que o driver divide com a placa, em 6 cenários e com 4 falhas que você liga.
- **Rede de bolso:** dois computadores na mesma LAN (`ana` e `bia`), um roteador (`r1`), um servidor (`web`) e um provedor que nunca responde. O motor roda tudo num relógio virtual, quadro a quadro, em 5 cenários de lição.
- **Minhas peças:** um seletor troca as peças de referência pelas suas, cada uma na última versão que passou nos testes. A rede roda o seu código e, quando ele quebra, o app diz a peça e a linha.
- **Emissor e retransmissão:** a mesma conexão vista por quem manda os dados, com diagrama de sequência, gráfico tempo × sequência no estilo do tcptrace e a janela do emissor.
- **20 capítulos:** 2 em cada uma das partes **Bits e bytes**, **A placa e o driver** e **Protocolos em bytes**, 7 em **Fundamentos**, sobre a pilha, e 7 em **HTTP do zero**, sobre o protocolo. Os exemplos saem dos cenários que você abre na rede.
- **52 figuras**, 47 nos capítulos e 5 nos checkpoints, a maioria rodada pela própria rede do curso: perca qualquer bloco de uma janela, feche as duas pontas ao mesmo tempo, limite uma fila e veja o serrote, corte um pedido onde quiser, siga um aperto de mãos TLS como quem espiona a linha o vê.
- **4 desafios:** a pilha inteira sob perdas pesadas, um leitor lento e duas conexões ao mesmo tempo, cada um com prazo no relógio virtual.
- **Cliente HTTP:** 7 pedidos prontos e um que você mesmo escreve, mandados de `ana` para `web` pela rede de bolso, com cada byte da resposta na tela.
- **Português e inglês:** capítulos, enunciados, dicas, nomes dos testes e os comentários do código inicial existem nos dois idiomas.

## Visão geral e o mapa da pilha

O curso abre no mapa da sua pilha, embaixo de um cartão que leva ao primeiro capítulo por ler ou à próxima peça. À esquerda ficam as camadas que rodam em `ana` e em `web`, da aplicação até a interface de rede; no meio, o roteador com a tabela de `r1` e os fios com a latência de cada um. Embaixo da interface de rede ficam as duas partes abaixo dela, os pacotes e o driver, com quantas peças você já resolveu. Cada peça aparece como sua (passa em todos os testes), começada ou ainda a do curso. Abaixo do mapa, atalhos levam aos capítulos, aos laboratórios e às peças opcionais.

![Visão geral: o mapa da pilha de ana e web, r1 no meio e a peça selecionada no painel](../../screenshots/pt-BR/courses/tcp/overview.png)

Clicar numa peça a abre no painel da direita: o que você escreve, o capítulo que a explica, quantos testes passam, onde ela roda (`ana`, `bia` e `web`, ou só `r1`, no caso do roteador) e se a rede está usando a sua versão ou a referência. Dali, **Começar esta peça** (ou **Abrir o checkpoint**, depois de começada) vai para o código e **Ver na rede de bolso**, para uma execução.

## A placa e o driver

A primeira parte obrigatória é a de baixo. A placa de rede é simulada: não há hardware de verdade, ela roda no mesmo relógio virtual do resto do curso e se comporta como uma placa virtio, com dois anéis na memória que ela e o driver dividem. Ela devolve vagas, levanta interrupções e recusa um driver que quebra o combinado.

| # | Peça | O que ensina |
| --- | --- | --- |
| 1 | `DescriptorRing` | um anel de vagas que dois lados dividem |
| 2 | `startCard` | acordar a placa e combinar o que cada lado sabe |
| 3 | `FrameTransmitter` | entregar quadros, e parar antes de o anel transbordar |
| 4 | `FrameReceiver` | buffers vazios de antemão, e um tamanho que pode mentir |
| 5 | `ReceivePoller` | uma interrupção para muitos quadros |

## Protocolos em bytes

A segunda parte escreve e lê o que vai nos quadros, byte a byte:

| # | Peça | O que ensina |
| --- | --- | --- |
| 1 | `internetChecksum`, `checksumHolds`, `tcpChecksum` | a soma de 16 bits, o vai-um e o pseudocabeçalho |
| 2 | Ethernet e ARP | o quadro e a pergunta do endereço |
| 3 | O pacote IPv4 | 20 bytes, uma soma, e onde o pacote acaba de verdade |
| 4 | Ping e traceroute | ICMP: a pergunta, a resposta e os erros do caminho |
| 5 | UDP | portas, um tamanho e uma soma |
| 6 | DNS | de um nome a um endereço, com nomes que apontam para trás |
| 7 | O segmento TCP | as mensagens da sua pilha, como vão no cabo |

Quem nunca leu hexadecimal pode começar em **Bits e bytes**: dois capítulos e quatro peças opcionais sobre máscaras, campos menores que um byte e a ordem dos bytes. Nenhuma parte tranca a seguinte, e dá para começar em qualquer camada.

## Caminho completo

As mesmas peças, juntas. Uma execução mostra as camadas de `ana`, da aplicação ao cabo, e o player acende uma de cada vez. Entre o driver e a placa ficam os dois anéis, 4 vagas para enviar e 8 para receber, com o dono de cada uma, e se as interrupções estão ligadas. O quadro do passo aparece byte a byte, e o painel lista os campos dele.

![Caminho completo no meio de uma rajada: o driver toca a campainha com o quadro 13 no anel de envio, três quadros recebidos esperam no outro, e as interrupções estão desligadas](../../screenshots/pt-BR/courses/tcp/full-path.png)

Os cenários são **Ping**, **Traceroute**, **DNS**, **Uma página**, **Uma página longa**, com quadros que não cabem no anel de envio, e **Uma rajada**, com mais quadros do que buffers vazios. As falhas são interrupções que chegam atrasadas, uma placa que segura os buffers enviados, um tamanho errado e um bit virado no cabo. Com **Minhas peças**, tudo do driver ao HTTP é o código que você escreveu.

## Construa sua pilha

Cada checkpoint traz o enunciado com o contrato, um editor com destaque de TypeScript e sugestões depois do ponto, e a lista de testes. **Testar** (⌘↩) roda os testes. Cada teste é uma sequência de passos ("faz isto, confere aquilo"), e quando um passo falha o app mostra o valor esperado, o obtido e a linha do seu arquivo. Quando o código não compila ou um teste falha, **Explicar** pede ao modelo do próprio Mac que diga o que deu errado.

![Checkpoint do Reassembler com os testes passando e a fita de bytes acima dos passos](../../screenshots/pt-BR/courses/tcp/checkpoint.png)

No Reassembler, a fita mostra passo a passo o que a sua peça escreveu e guardou ao lado do que a referência faria. O painel da direita alterna entre a **Leitura** (por que a peça existe e as regras dela) e o **Enunciado**. As dicas abrem uma de cada vez, e a solução fica atrás de uma confirmação. Quando todos os testes passam, **Ver a solução** mostra a peça de referência, pronta para copiar ou carregar no editor.

| # | Peça | O que ensina |
| --- | --- | --- |
| 0 | `ByteStream` | uma fila de bytes com capacidade |
| 1 | `Reassembler` | pedaços fora de ordem viram um fluxo |
| 2 | `TCPReceiver` | número de sequência de 32 bits, ack e janela |
| 3 | `TCPSender` | janela, temporizador e retransmissão |
| 5 | `NetworkInterface` | ARP, do endereço IP ao endereço MAC |
| 6 | `Router` | prefixo mais longo e TTL |

A numeração segue a do [CS 144 de Stanford](https://cs144.github.io/), de onde vem a ideia. O checkpoint 4 do CS 144 mede a internet de verdade, e isso não cabe numa rede simulada.

Mais duas peças, em **Além do CS 144**, são opcionais:

| # | Peça | O que ensina |
| --- | --- | --- |
| 1 | `RTTEstimator` | um RTO medido pelos acks, com o algoritmo de Karn |
| 2 | `CongestionControl` | partida lenta, prevenção de congestionamento e a resposta à perda |

A Rede de bolso só usa a segunda: com o seu `CongestionControl`, o cenário **Gargalo** termina em 5,5 s de tempo virtual, e não em 22,1 s. Nela, os cabeçalhos não levam checksum e o RTO continua fixo; os checksums estão no Caminho completo.

## Rede de bolso

Cinco cenários, cada um com uma lição: **Handshake**, **Perda no meio**, **Janela cheia**, **Roteamento** e **Gargalo**. O player avança um evento por vez (⌘→ e ⌘←), e uma frase conta o que acabou de acontecer. Os quadros andam pelos fios, e o que se perde para no meio do caminho com um ×.

![Rede de bolso no passo em que o enlace derruba o segmento 1001, com os cabeçalhos Ethernet, IPv4 e TCP do quadro perdido no painel](../../screenshots/pt-BR/courses/tcp/network-loss.png)

O painel abre o quadro do passo atual, ou qualquer quadro em que você clicar, camada por camada: Ethernet, ARP ou IPv4, e TCP, com as flags, a janela e os números de sequência relativos ou como vão no fio. Embaixo ficam as conexões abertas, com emissor e receptor lado a lado: bytes em voo, retransmissões, RTO, ack, janela e bytes entregues.

Com **Minhas peças**, o motor usa o código que você escreveu no lugar da referência: de cada peça que passou em todos os testes, a última versão que passou. Mexer numa peça nunca quebra a rede no meio do caminho; o código novo entra quando passar de novo. Se uma peça lança uma exceção ou devolve algo fora do contrato, a execução para ali e diz qual peça foi, com a linha da exceção.

## Emissor e retransmissão

A mesma execução, vista do lado de quem manda os dados. À esquerda, o diagrama de sequência entre `ana` e `web`: a seta perdida para no meio do fio, e o tempo parado à espera do temporizador vira uma quebra (`≈ 1,0 s sem novidade`). À direita, o gráfico tempo × sequência mostra os segmentos enviados, os retransmitidos, a escada do ack e o limite da janela.

![Emissor e retransmissão no cenário Perda no meio, com o diagrama de sequência, o gráfico tempo × sequência e a janela do emissor](../../screenshots/pt-BR/courses/tcp/sender.png)

Embaixo ficam a janela do emissor em números de sequência (confirmados, em voo, o que ainda cabe, perdidos), a fila dos segmentos à espera de ack e o temporizador: RTO, quando vence, retransmissões seguidas e o próximo seq. O painel explica o momento atual, como um temporizador que venceu e o valor para o qual o RTO dobrou.

## Fundamentos

Sete capítulos, em ordem: **Camadas e envelopes**, **MAC, IP e porta**, **Uma conexão inteira**, **Perda, janela e tempo**, **Controle de congestionamento**, **O que um TCP real tem a mais** e **Da rede de bolso à internet**. Os exemplos saem dos cenários, e cada capítulo termina com um **Para ver** que diz qual cenário abrir e o que procurar. *O que um TCP real tem a mais* compara a sua pilha com a do seu computador: controle de congestionamento, checksums, MSS e Nagle, RTO medido, TIME_WAIT e opções do cabeçalho. O último olha o caminho entre as duas pontas: NAT, fragmentação, traceroute, DHCP e DNS.

## Desafios

Os testes de cada checkpoint olham uma peça de cada vez. Um desafio roda a pilha inteira, com as suas peças que passam nos testes e a referência no resto, e vence quem entrega todos os bytes íntegros e fecha todas as conexões dentro do prazo. Só conta o desafio que rodou com ao menos uma peça sua.

![Desafios depois de rodar com as soluções de referência no lugar das suas peças, cada um com o tempo contra o prazo](../../screenshots/pt-BR/courses/tcp/challenges.png)

| Desafio | Cenário | Prazo |
| --- | --- | --- |
| Rajada | `ana` manda 10.000 bytes e cinco segmentos seguidos se perdem, só na primeira vez que passam | 8 s |
| Leitor lento | `web` aceita 800 bytes de cada vez e lê 100 a cada 100 ms, enquanto `ana` manda 12.000 | 20 s |
| Hora do rush | `ana` e `bia` mandam 20.000 bytes cada uma para a mesma porta, com 15% de perda | 4 s |
| Link ruim | 64 KB por um enlace que perde um em cada cinco segmentos, dados e acks | 100 s |

Cada execução aparece desenhada contra o prazo, ao lado do tempo da referência, e **Ver na rede** a abre quadro a quadro. As perdas saem de um hash do número do quadro, e não de um sorteio, então toda execução é igual e a sua pode ser comparada com a da referência. Passar nos testes e perder o prazo quase sempre quer dizer um emissor que espera mais do que devia.

## HTTP do zero

A última parte obrigatória põe uma aplicação em cima da pilha. Sete capítulos tratam do protocolo primeiro: **O que é HTTP**, **Um fluxo, não mensagens**, **A requisição por dentro**, **Respostas e status**, **Cache e cookies**, **Bytes, HTTP/2 e HTTP/3** e **HTTPS: TLS por baixo do HTTP**. Depois, sete checkpoints montam o servidor, com o mesmo editor e o mesmo tipo de teste:

| # | Peça | O que ensina |
| --- | --- | --- |
| 1 | `parseRequestLine` | a primeira linha de uma requisição, achada num fluxo de bytes |
| 2 | `Headers` | campos nome: valor, um por linha, até a linha vazia |
| 3 | `RequestParser` | uma máquina de estados que junta linha, cabeçalhos e corpo |
| 4 | `ResponseWriter` | linha de status, cabeçalhos e corpo, nessa ordem |
| 5 | `ChunkedBody` | um corpo em pedaços, sem saber o tamanho antes |
| 6 | `HTTPConnection` | uma conexão TCP, uma requisição, um handler e a resposta |
| 7 | `PersistentConnection` | vários pedidos na mesma conexão, e a sobra de um é o começo do próximo |

A sequência se inspira no curso [Learn the HTTP Protocol in Go](https://www.boot.dev/courses/learn-http-protocol-golang), da boot.dev, que constrói um servidor HTTP/1.1 do zero em Go; o curso o credita no primeiro capítulo e no menu Ajuda. Não há socket de verdade: os bytes que o servidor lê saem do seu `Reassembler`, e os que ele escreve vão embora pelo seu `TCPSender`. Um pedido malformado recebe 400, e um handler que quebra, 500. Na rede de bolso, `web` atende um pedido por conexão; o `PersistentConnection` roda nos testes dele.

![Cliente HTTP depois de GET /stream/5: o pedido, a resposta crua em chunked e os cinco pedaços e o trailer que ana leu](../../screenshots/pt-BR/courses/tcp/http-client.png)

O **Cliente HTTP** manda um pedido de `ana` e o mostra ao lado da resposta crua, com os CRLF e os bytes fora do ASCII à vista, e embaixo o que `ana` leu: status, campos, o corpo como texto, os pedaços e os trailers, ou uma imagem. Os pedidos prontos são uma página (`GET /`), um eco por POST, um 400 que a aplicação escolhe (`GET /refuse`), um fluxo chunked com trailer (`GET /stream/5`), um PNG de 150 bytes, uma página de 6 KB que perde um segmento na WAN e um pedido malformado. O oitavo é o que você escreve. **Minhas peças** vale aqui também, o painel diz de quem eram as peças que responderam, e **Ver na rede** abre a mesma troca na Rede de bolso.

## Como é conferido

O alvo `TCPCoreTests` do Learn Things tem 163 testes, muitos rodando uma vez por idioma, que conferem que:

- a solução de referência de cada checkpoint passa em todos os testes dele, e o código inicial falha numa verificação, não numa exceção, inclusive nas peças opcionais;
- 282 respostas erradas plausíveis, de 4 a 22 por checkpoint, falham em ao menos um teste em cada idioma;
- um laço infinito estoura o tempo só do teste em que roda, e um erro de sintaxe ou uma exceção apontam a linha do aluno;
- os cenários e os quatro desafios rodam com as soluções carregadas como arquivos do aluno, a referência vence todos os desafios, um emissor que nunca volta o RTO ao inicial perde o prazo do Link ruim, e o Gargalo termina nos tempos registrados, com e sem a janela de congestionamento;
- o caminho completo chega ao mesmo resultado nos dois idiomas em todos os cenários, cada falha tem o efeito que anuncia, e um driver que quebra o combinado é parado pela placa;
- os números que os capítulos e as figuras citam saem da rede ou do modelo da figura;
- o servidor de referência responde a cada pedido do Cliente HTTP com o status esperado, as peças do aluno tomam o lugar das de referência dentro do servidor, e o leitor do cliente acusa corpo incompleto e pedaço quebrado;
- os dois idiomas têm os mesmos checkpoints, testes, dicas, regras e capítulos, o mesmo código inicial e a mesma solução fora os comentários, nada de português no texto em inglês e nada de inglês na prosa em português.

```bash
swift test --filter TCPCoreTests
```

Três scripts de Node em `tools/tcp/` rodam a mesma pilha sem o app. O `check.mjs` roda os testes de um checkpoint contra a solução e contra o código inicial (os das outras partes levam `bits/`, `driver/`, `wire/`, `http/` ou `beyond/` na frente), o `sim.mjs` roda cenários e resume cada execução, e o `path.mjs` escreve um caminho completo evento a evento:

```bash
node tools/tcp/check.mjs sender -v
```

```bash
node tools/tcp/sim.mjs perda desafio-rush
```

```bash
node tools/tcp/path.mjs dns --faults flip
```

## Como é feito

A pilha e a rede rodam no JavaScriptCore. As peças de referência estão em [`Resources/tcp/js/bits.ts`](../../../Resources/tcp/js/bits.ts), [`driver.ts`](../../../Resources/tcp/js/driver.ts), [`wire.ts`](../../../Resources/tcp/js/wire.ts), [`stack.ts`](../../../Resources/tcp/js/stack.ts), [`http.ts`](../../../Resources/tcp/js/http.ts) e [`beyond.ts`](../../../Resources/tcp/js/beyond.ts), e o motor, com os computadores, os fios, o relógio virtual e os cenários, é o [`net.ts`](../../../Resources/tcp/js/net.ts). A placa simulada e o caminho completo estão em [`path.ts`](../../../Resources/tcp/js/path.ts). O sucrase tira os tipos do seu TypeScript antes de rodar, e um vigia interrompe laços infinitos. Enunciados, testes, leituras e textos das telas ficam em [`Resources/tcp/en`](../../../Resources/tcp/en) e [`Resources/tcp/pt`](../../../Resources/tcp/pt).

O [`Sources/TCPCore`](../../../Sources/TCPCore) roda a rede e lê o resultado: a reprodução passo a passo, o rastro do emissor, o veredito dos desafios e o leitor de mensagens HTTP. O [`Sources/TCPUI`](../../../Sources/TCPUI) tem as telas: visão geral, Caminho completo, Rede de bolso, Emissor, Desafios e Cliente HTTP. As telas de checkpoint e de leitura são as mesmas dos outros cursos de construir peças, em [`Sources/PieceUI`](../../../Sources/PieceUI).
