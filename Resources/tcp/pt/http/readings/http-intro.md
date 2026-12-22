## Pedido e resposta

O HTTP é uma conversa de duas falas. O cliente manda um **pedido**: o que quer (o método), de onde (o alvo) e alguns detalhes (os cabeçalhos). O servidor manda uma **resposta**: um código que diz como foi, os detalhes dele e, quase sempre, um corpo. Depois disso a conversa acabou. O servidor não guarda nada sobre o cliente entre um pedido e outro; o que precisa ser lembrado vai no próprio pedido, num cabeçalho ou num cookie.

No HTTP/1.1, as duas falas são texto que qualquer um lê. É isto que o `curl -v` mostra quando pede a página inicial ao servidor que você vai construir (`>` é o que saiu, `<` o que voltou):

```console
> GET / HTTP/1.1
> Host: 192.168.7.10
> User-Agent: curl/8.7.1
> Accept: */*
>
< HTTP/1.1 200 OK
< content-length: 226
< connection: close
< content-type: text/html; charset=utf-8
<
<html> ...
```

Por baixo, cada linha termina com dois bytes, CR e LF (`\r\n`), e uma linha vazia separa os cabeçalhos do corpo. Todo o resto desta parte do curso sai daí.

## Onde o HTTP mora

O HTTP não sabe nada de pacotes, perdas ou rotas. Ele supõe um canal que entrega bytes em ordem, sem buracos, nos dois sentidos, e esse canal é o TCP. Na rede de bolso, o pedido de ana vira segmentos no `TCPSender`, atravessa r1, é remontado pelo `Reassembler` de web e só então chega ao parser de HTTP. A resposta faz o caminho de volta.

Essa divisão é o motivo de existir uma pilha. Quem escreve o servidor HTTP não precisa pensar em retransmissão, e quem escreve o TCP não precisa saber que os bytes são uma página. No último checkpoint você liga as duas metades: o `HTTPConnection` lê do `ByteStream` que o TCP encheu e escreve no que o TCP vai esvaziar.

## De 0.9 a 3

O HTTP nasceu em 1991, no CERN, com Tim Berners-Lee, e cabia numa linha: `GET /pagina`, sem versão, sem cabeçalhos, e a resposta era o HTML puro, terminado pelo fechamento da conexão. Essa versão ficou conhecida depois como HTTP/0.9.

O HTTP/1.0 (RFC 1945, 1996) trouxe a versão na linha de pedido, os cabeçalhos, os códigos de status e o `Content-Type`: deu para mandar imagens, não só texto. O HTTP/1.1 (RFC 2068 em 1997, refeita na RFC 2616 em 1999) tornou o `Host` obrigatório, o que permite vários sites num mesmo IP, passou a manter a conexão aberta entre pedidos por padrão e criou o chunked.

Em 2014 a RFC 2616 foi dividida em seis (7230 a 7235), e em 2022 tudo foi reorganizado de novo: a RFC 9110 descreve a **semântica** (o que é um método, o que quer dizer cada código, para que serve cada campo), e a RFC 9112 descreve a **sintaxe** do HTTP/1.1, os bytes no fio. O HTTP/2 (RFC 9113) e o HTTP/3 (RFC 9114) mudam só a sintaxe: um `GET` com `200 OK` quer dizer a mesma coisa nas três versões.

## Como ler a gramática

As RFCs descrevem o formato em ABNF, uma notação de regras. Esta é a mensagem HTTP/1.1 inteira, da RFC 9112, seção 2.1:

```text
HTTP-message   = start-line CRLF
                 *( field-line CRLF )
                 CRLF
                 [ message-body ]
```

`CRLF` é o par `\r\n`; `SP` é um espaço. `*( ... )` quer dizer zero ou mais repetições, e `[ ... ]` quer dizer opcional. Lida em voz alta: uma linha inicial, qualquer número de linhas de campo, uma linha vazia e, talvez, um corpo. A linha inicial é a de pedido ou a de status, cada uma com a sua regra, e os checkpoints citam a seção de cada uma.

```figure http-message-grammar
A regra ao lado da resposta que o `curl` mostrou: a linha inicial, três linhas de campo, a linha vazia e o corpo.
```

A ABNF diz o que é válido, não o que fazer com o inválido. Isso fica no texto em volta, com as palavras MUST, SHOULD e MAY: "um servidor MUST responder 400" é uma ordem; "SHOULD" é uma recomendação forte com exceções. É nessas frases que estão as decisões dos testes.

## O que você vai construir

A sequência se inspira no curso *Learn the HTTP Protocol in Go*, da boot.dev, que constrói um servidor HTTP/1.1 do zero em Go. Aqui o servidor é em TypeScript e roda na rede de bolso, em cima da pilha TCP dos checkpoints anteriores:

- **Linha de pedido**: `GET / HTTP/1.1`, achada num fluxo que pode estar pela metade.
- **Cabeçalhos**: os campos `nome: valor`, com as regras que evitam ataques.
- **Requisição inteira**: a máquina de estados que junta tudo, e o corpo.
- **Resposta**: linha de status, cabeçalhos padrão e corpo, na ordem.
- **Chunked**: corpo em pedaços, para quando o tamanho não é conhecido.
- **Servidor**: a conexão que liga o parser, a aplicação e o TCP.

No fim, a tela **Cliente HTTP** manda pedidos de ana para web pela rede de bolso e mostra os bytes de ida e de volta, com as suas peças ou com as de referência.
