## Caracteres não são bytes

Em todo o curso, um caractere de uma string conta como um byte. Para a pilha TCP isso basta; para o HTTP, que carrega texto em qualquer língua, é preciso ver a diferença. O `Content-Length` conta **bytes**, e a codificação UTF-8 usa de um a quatro bytes por caractere:

```figure utf8-bytes
Digite: cada caractere vira de 1 a 4 bytes em UTF-8. O `Content-Length` conta bytes, não caracteres.
```

O primeiro byte diz quantos vêm: começa com `0` se é só ele, com `110` se são dois, `1110` se são três, `11110` se são quatro. Os seguintes começam com `10`. Assim, quem cai no meio de um texto sabe se está no começo de um caractere, e um texto em ASCII é o mesmo nos dois mundos.

A página `GET /` de web, em português, tem acentos. O servidor converte o texto para UTF-8 antes de medir, e só então escreve `Content-Length`. O erro comum é medir com o `length` da linguagem. Em JavaScript, `'<p>Não há café</p>'.length` dá 18, e no fio são 21 bytes. Um servidor em Node que mandou 18 no `Content-Length` entregou ao `curl` isto:

```console
$ curl -s http://127.0.0.1:8098/
<p>Não há café<
```

Faltam 3 bytes no fim, um por acento. Numa página só com ASCII o erro não aparece. O `charset=utf-8` do `Content-Type` diz ao cliente como fazer o caminho de volta, dos bytes para os caracteres.

## Arquivos binários

Para o HTTP, um PNG é igual a uma página: bytes com um `Content-Type` e um tamanho. O corpo pode ter qualquer valor de byte, inclusive zero, e qualquer quantidade de CRLF, porque ninguém procura linhas dentro dele. É por isso que o corpo é medido, e não delimitado.

A assinatura no começo de todo PNG mostra o que acontecia quando alguém tratava binário como texto:

```figure png-signature
Os oito bytes que abrem todo PNG, e como eles chegam depois de cada conversão: o byte que mudou denuncia o estrago.
```

O `89` detecta um canal que zerava o oitavo bit. O CR LF detecta uma conversão de fim de linha do Windows para o Unix, e o LF sozinho, a conversão no sentido contrário. O `1A`, o Ctrl-Z, fazia a linha de comando dos PCs antigos parar ali ao mostrar o arquivo na tela. Um arquivo que passou por uma dessas conversões chega com a assinatura estragada e é recusado logo. No cenário **GET /globe.png**, os 150 bytes de uma imagem atravessam a rede de bolso, e a tela Cliente HTTP desenha a imagem que chegou.

Um vídeo sai do mesmo jeito, com o mesmo código. O tamanho muda; a ideia, não.

## HTTP/2: o mesmo significado em quadros

O capítulo *Respostas e status* acabou num impasse: uma conexão poupa apertos de mãos, mas a resposta lenta segura as outras; seis conexões separam as respostas, mas custam seis vezes mais. O problema é que, no HTTP/1.1, nada nos bytes diz de qual resposta eles são. A ordem é a única pista.

O HTTP/2 (RFC 9113) põe essa informação no fio. Ele não mexe em métodos, códigos ou campos, só no formato. A mensagem vira **quadros** binários, e cada quadro começa com 9 bytes: o tamanho (3), o tipo (1), as flags (1) e o número do **fluxo** a que ele pertence (4). `00 00 05 00 01 00 00 00 03` quer dizer: 5 bytes de conteúdo, tipo `DATA`, último quadro do fluxo, fluxo 3. Cada par de pedido e resposta é um fluxo, e os que o cliente abre têm número ímpar.

```figure h2-multiplexing
Três respostas numa conexão. No HTTP/2 cada quadro diz de que fluxo é, e os fluxos se intercalam.
```

Com o html atrasado, o css não espera mais por ele. O número de quadros é o mesmo nos dois fios: o HTTP/2 não manda menos, manda em outra ordem. O preço são 9 bytes por quadro, e um quadro leva até 16.384 bytes de conteúdo, a não ser que o outro lado aceite mais.

Dividir uma conexão traz de volta problemas que o TCP já tinha resolvido, um andar acima. Quem recebe pode estar pronto para o css e sem espaço para um vídeo. Por isso cada fluxo tem a sua janela, que começa em 65.535 bytes, e a conexão tem outra, somando todos. É o controle de fluxo do capítulo sobre perda, feito de novo com quadros `WINDOW_UPDATE`. E quem envia precisa escolher qual fluxo vai primeiro: o cliente dá uma urgência a cada pedido (RFC 9218), e a chave "css urgente" da figura mostra o efeito.

Os cabeçalhos também mudaram. No HTTP/1.1, um `User-Agent` de 120 bytes vai inteiro em cada pedido. O HTTP/2 os comprime com o **HPACK**: uma tabela fixa com 61 campos comuns e outra que cresce com o que já passou. Um campo repetido vira um número, quase sempre de um byte. A tabela é da conexão, então os dois lados têm de vê-la mudar na mesma ordem. Na prática, os navegadores só usam o HTTP/2 com TLS, então ele quase sempre aparece cifrado.

## HTTP/3: trocar o TCP

Um bloqueio sobrou, e o HTTP/2 não alcança. Os quadros têm fluxo, mas o TCP não sabe disso: para ele tudo é uma fila só de bytes. Se um segmento se perde, o `Reassembler` segura tudo o que veio depois até a retransmissão chegar, inclusive os quadros de fluxos que não tinham nada a ver com a perda.

```figure hol-blocking
Perca um pacote. No TCP, tudo o que veio depois espera por ele; no QUIC, só o fluxo dele.
```

A ordem única é exatamente o que o TCP promete, e aqui é ela que atrapalha. Com seis conexões de HTTP/1.1, uma perda parava uma de seis respostas; com uma de HTTP/2, para todas. Numa rede ruim, a versão nova podia ser a mais lenta.

O HTTP/3 (RFC 9114) roda sobre o **QUIC** (RFC 9000), que roda sobre o UDP. O QUIC refaz o que o TCP fazia: confirmação, retransmissão, controle de fluxo e de congestionamento. Mas a ordem é por fluxo. O que ele muda no caminho:

- **O número é do pacote, e nunca se repete.** O dado perdido vai de novo num pacote de número novo, e a posição dele está dentro, no quadro `STREAM`: fluxo e posição. No TCP, sem a opção de marca de tempo, o ack de um segmento repetido não diz a qual das duas cópias responde, e por isso não serve para medir o RTT. No QUIC essa dúvida não existe.
- **O aperto de mãos é um só.** O TLS 1.3 vem dentro do protocolo, e a conexão e a cifra ficam prontas na mesma ida e volta. O pedido sai na seguinte.
- **A conexão tem um identificador.** No TCP ela é os dois IPs e as duas portas, e trocar o Wi-Fi pelo 4G muda um deles e a derruba. No QUIC ela é um número combinado entre os dois, e continua de onde estava.

Para um servidor já visitado há um atalho, o **0-RTT**: o cliente guarda uma chave da última vez e manda o pedido já no primeiro pacote. Esse pacote pode ser copiado no caminho e mandado de novo, e um site com muitos servidores não tem como garantir que algum deles note a cópia. Por isso o 0-RTT só serve para o que se pode repetir, como um `GET` sem efeito.

O navegador não adivinha que o servidor fala HTTP/3. Ele chega pelo TCP, e a resposta avisa: a de `https://example.com` traz `alt-svc: h3=":443"; ma=86400`, ou "nas próximas 24 horas, tente o HTTP/3 na porta UDP 443". Se o UDP estiver bloqueado, fica no HTTP/2.

O motivo de construir isso sobre o UDP, em vez de mudar o TCP, é prático: o TCP mora no sistema operacional, e roteadores e firewalls pelo caminho conhecem o formato dele e estranham mudanças, coisas que levam anos para atualizar. O UDP já passa por eles, o QUIC é cifrado quase por inteiro e não dá ao caminho nada para mexer, e ele roda dentro do próprio aplicativo, que se atualiza em semanas.

## O que o nosso servidor não faz

O servidor desta parte é uma versão de estudo. Um servidor de verdade também:

- mantém a conexão aberta para vários pedidos e escolhe quando fechar, que é o exercício HTTP 7 · Conexão persistente;
- lê corpos em chunked e responde `100 Continue` a quem pede;
- exige o `Host` e recusa `Content-Length` junto com `Transfer-Encoding`, o que a peça do HTTP 7 também faz;
- recusa CR, LF e NUL no valor de um cabeçalho;
- limita o tamanho da linha, dos cabeçalhos e do corpo, e o tempo de cada leitura, contra quem manda um byte por minuto para segurar conexões abertas;
- fala TLS na porta 443, para ninguém no caminho ler ou alterar os bytes, que é o próximo capítulo.

Cada item é uma mudança em uma das peças que você escreveu, e nenhum muda a ideia: ler um fluxo, achar as bordas, responder no mesmo formato.
