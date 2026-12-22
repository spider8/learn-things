## Caracteres não são bytes

Em todo o curso, um caractere de uma string conta como um byte. Para a pilha TCP isso basta; para o HTTP, que carrega texto em qualquer língua, é preciso ver a diferença. O `Content-Length` conta **bytes**, e a codificação UTF-8 usa de um a quatro bytes por caractere:

```figure utf8-bytes
`a` ocupa 1 byte em UTF-8, `á` ocupa 2, `€` ocupa 3 e `🙂` ocupa 4: quatro caracteres, dez bytes.
```

A página `GET /` de web, em português, tem acentos. O servidor converte o texto para UTF-8 antes de medir, e só então escreve `Content-Length`. Medir o texto antes de converter daria um número menor que o de bytes no fio, e o cliente cortaria o fim da página. O `charset=utf-8` do `Content-Type` diz ao cliente como fazer o caminho de volta.

## Arquivos binários

Para o HTTP, um PNG é igual a uma página: bytes com um `Content-Type` e um tamanho. O corpo pode ter qualquer valor de byte, inclusive zero, e qualquer quantidade de CRLF, porque ninguém procura linhas dentro dele. É por isso que o corpo é medido, e não delimitado.

A assinatura no começo de todo PNG mostra o que acontecia quando alguém tratava binário como texto:

```figure png-signature
Os oito bytes que abrem todo PNG, e como eles chegam depois de cada conversão: o byte que mudou denuncia o estrago.
```

O `89` detecta um canal que zerava o oitavo bit. O CR LF detecta uma conversão de fim de linha do Windows para o Unix, e o LF sozinho, a conversão no sentido contrário. O `1A`, o Ctrl-Z, fazia a linha de comando dos PCs antigos parar ali ao mostrar o arquivo na tela. Um arquivo que passou por uma dessas conversões chega com a assinatura estragada e é recusado logo. No cenário **GET /globe.png**, os 150 bytes de uma imagem atravessam a rede de bolso, e a tela Cliente HTTP desenha a imagem que chegou.

Um vídeo sai do mesmo jeito, com o mesmo código. O tamanho muda; a ideia, não.

## HTTP/2: o mesmo significado em quadros

O HTTP/2 (RFC 9113) não mexe em métodos, códigos ou campos, só no formato no fio. A mensagem vira **quadros** binários com tamanho e tipo: um quadro `HEADERS` com os campos, quadros `DATA` com o corpo. Cada quadro leva o número de um **fluxo**, e vários pedidos e respostas se intercalam na mesma conexão TCP. Uma resposta lenta não segura mais as outras.

Os cabeçalhos são comprimidos com o HPACK, que guarda uma tabela dos campos já mandados: um `User-Agent` repetido em cada pedido vira um índice de um byte. Na prática, os navegadores só usam o HTTP/2 com TLS, então ele quase sempre aparece cifrado.

Um bloqueio sobrou: o do próprio TCP. Se um segmento se perde, o `Reassembler` segura tudo o que veio depois até a retransmissão chegar, inclusive os quadros de outros fluxos, que não tinham nada a ver com a perda.

## HTTP/3: trocar o TCP

O HTTP/3 (RFC 9114) roda sobre o **QUIC** (RFC 9000), que roda sobre o UDP. O QUIC refaz o que o TCP fazia: números de sequência, acks, retransmissão, controle de congestionamento. Mas cada fluxo tem a sua ordem, e uma perda só atrasa os fluxos que tinham dados naquele pacote. A cifra TLS 1.3 vem dentro do próprio protocolo, e uma conexão a um servidor já visitado pode mandar dados já no primeiro pacote.

O motivo de construir isso sobre o UDP, em vez de mudar o TCP, é prático: o TCP mora no sistema operacional, e roteadores e firewalls pelo caminho conhecem o formato dele e estranham mudanças, coisas que levam anos para atualizar. O UDP já passa por eles, o QUIC é cifrado quase por inteiro e não dá ao caminho nada para mexer, e ele roda dentro do próprio aplicativo, que se atualiza em semanas.

## O que o nosso servidor não faz

O servidor desta parte é uma versão de estudo. Um servidor de verdade também:

- mantém a conexão aberta para vários pedidos, e escolhe quando fechar;
- lê corpos em chunked e responde `100 Continue` a quem pede;
- exige o `Host` e recusa `Content-Length` junto com `Transfer-Encoding`;
- limita o tamanho da linha, dos cabeçalhos e do corpo, e o tempo de cada leitura, contra quem manda um byte por minuto para segurar conexões abertas;
- fala TLS na porta 443, para ninguém no caminho ler ou alterar os bytes.

Cada item é uma mudança em uma das peças que você escreveu, e nenhum muda a ideia: ler um fluxo, achar as bordas, responder no mesmo formato.
