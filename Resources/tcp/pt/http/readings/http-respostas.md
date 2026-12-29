## A linha de status

`HTTP/1.1 404 Not Found`: a versão, o código e uma frase. A frase está ali para quem lê o tráfego; o cliente decide tudo pelo código, e um servidor pode mandar a frase vazia. O espaço antes dela continua obrigatório, e é por isso que o `ResponseWriter` escreve `HTTP/1.1 418 ` com o espaço no fim.

## As cinco classes

O primeiro dígito diz a classe, e um cliente que não conhece um código específico trata como o `x00` da classe:

- **1xx, informativo**: a resposta de verdade ainda vem. `100 Continue` diz ao cliente que pode mandar o corpo grande.
- **2xx, sucesso**: `200 OK`, `201 Created` depois de um `POST` que criou algo, `204 No Content` quando não há nada a devolver.
- **3xx, redirecionamento**: procure em outro lugar. `301` e `308` são mudanças permanentes, `302` e `307`, temporárias, e `304 Not Modified` diz que a cópia que o cliente já tem continua valendo.
- **4xx, erro do cliente**: `400 Bad Request`, `401` sem autenticação, `403` proibido, `404 Not Found`, `405` método não aceito, `413` corpo grande demais.
- **5xx, erro do servidor**: `500 Internal Server Error`, `502` e `504` quando um servidor no caminho falhou ou demorou, `503` quando está sobrecarregado.

A divisão entre 4xx e 5xx diz de quem é a culpa, e muda o que o cliente faz. Repetir um 400 não adianta; repetir um 503 depois de um tempo pode dar certo. O `418 I'm a teapot` veio de uma RFC de 1º de abril (a 2324, sobre um protocolo para cafeteiras) e ficou tão conhecido que a RFC 9110 o reservou, para ninguém dar outro significado a ele.

## Códigos que se confundem

**301 e 302 contra 307 e 308.** Os quatro mandam ir para outro lugar. A diferença é o que acontece com um `POST`: nos dois primeiros o cliente pode trocá-lo por um `GET`, e é o que os navegadores fazem; nos dois últimos ele tem de repetir o mesmo método, com o mesmo corpo. O `303 See Other` manda buscar o resultado com `GET`, sempre. É o certo depois de um formulário: recarregar a página repete a busca, e não a compra.

**401 contra 403.** O 401 quer dizer "não sei quem você é", e tem de trazer um `WWW-Authenticate` dizendo como se apresentar. O 403 quer dizer "entendi, e não pode": mandar as mesmas credenciais de novo não muda nada. Quem não quer nem contar que o recurso existe responde 404.

**429 contra 503.** Os dois pedem calma. O `429 Too Many Requests` é sobre você, que pediu demais; o 503 é sobre o servidor, que não dá conta de ninguém. Um `Retry-After: 30` diz quantos segundos esperar, e um cliente educado obedece.

O **304** só faz sentido junto com dois campos, `ETag` e `If-None-Match`, e é o assunto do próximo capítulo.

## O tipo do corpo

O `Content-Type` diz como interpretar os bytes, com um tipo MIME: `text/html`, `text/plain`, `application/json`, `image/png`. Para texto, um parâmetro diz a codificação: `text/html; charset=utf-8`. O cliente não deve adivinhar pelo conteúdo, e o cabeçalho `X-Content-Type-Options: nosniff` pede ao navegador que nem tente.

## Onde a resposta acaba

Uma resposta tem três jeitos de dizer onde termina, na ordem da RFC 9112, seção 6.3:

- `Transfer-Encoding: chunked`: o corpo acaba no pedaço de tamanho zero.
- `Content-Length`: o corpo tem esse número de bytes.
- Nenhum dos dois: o corpo vai até o servidor fechar a conexão.

Algumas respostas nunca têm corpo, digam o que disserem os cabeçalhos: as respostas a um `HEAD`, e as com código 1xx, 204 ou 304.

O último jeito, o mais antigo, é o do HTTP/0.9, e tem um defeito: um fechamento por falha na rede parece igual a uma resposta completa.

```figure response-end
A mesma resposta, três jeitos de dizer onde ela acaba. Derrube a conexão no meio: só um dos três não percebe.
```

Com `Content-Length`, o cliente sabe que faltam 5 dos 12 bytes. Com chunked, sabe que falta algo, sem saber quanto. Sem nenhum dos dois, ele guarda meia página e acha que está certo. O nosso servidor manda `Content-Length` (ou chunked) **e** fecha, com `Connection: close`. Assim o cliente sabe o tamanho e ainda tem o FIN como sinal de que não vem mais nada.

## Mandar antes de saber o tamanho

O `Content-Length` vai nos cabeçalhos, antes do corpo. Quem gera a página aos poucos, de uma consulta longa ou de um arquivo que ainda está sendo escrito, teria de guardar tudo na memória só para contar. O **chunked** resolve isso com um tamanho por pedaço, em hexadecimal, na frente de cada um:

```figure chunked-stream
Cada pedaço leva o tamanho em hexadecimal na frente; o de tamanho zero encerra.
```

O custo é pequeno. Um pedaço de 5 bytes gasta mais 5 (`5`, dois CRLF) e dobra de tamanho; um de 4.096 gasta mais 8 (`1000` e os dois CRLF), que são 0,2%. Por isso um servidor junta o que a aplicação escreve em pedaços de alguns KB. A ida é que não tem volta: o código 200 e os cabeçalhos já saíram, e se a consulta falhar no meio só resta fechar sem o pedaço zero.

## Conexões que ficam abertas

No nosso servidor cada resposta fecha a conexão, e uma página é feita de muitos arquivos. Faça a conta com 42 ms de ida e volta (o RTT) e 6 arquivos pequenos. Cada um paga uma ida e volta para abrir a conexão e outra para pedir: 6 × 84 = **504 ms**, quase tudo espera.

Sem `Connection: close`, o HTTP/1.1 mantém a conexão aberta depois da resposta. O aperto de mãos é pago uma vez: 42 + 6 × 42 = **294 ms**. O preço é que cada resposta precisa dizer exatamente onde acaba, porque o fim da conexão deixa de ser um sinal.

```figure keep-alive
Os mesmos recursos, quatro jeitos de usar conexões. Aumente o RTT ou atrase a primeira resposta e veja quem espera.
```

Dá para mandar os seis pedidos de uma vez, sem esperar as respostas. É o *pipelining*, e a conta cai para 42 + 42 = **84 ms**. Só que as respostas têm de voltar na ordem dos pedidos. Se a primeira demora 200 ms para ficar pronta, as outras cinco ficam prontas em 84 e só chegam em 284: é o **bloqueio no começo da fila** (*head-of-line blocking*).

O pipelining quase não foi usado, por isso e porque muitos proxies no caminho erravam a ordem. Os navegadores fizeram outra coisa: abrem até seis conexões por servidor. Também dá 84 ms, e a resposta lenta só segura a conexão dela. O custo sai do outro lado: seis apertos de mãos, seis conexões na memória do servidor, e seis conexões que começam devagar, cada uma sem saber quanto a rede aguenta. O HTTP/2 foi feito para ter as duas coisas ao mesmo tempo, e o capítulo *Bytes, HTTP/2 e HTTP/3* mostra como.

## Quem fecha, e quando

Uma conexão parada ocupa memória, e o servidor não espera para sempre: por padrão, o Node e o Apache fecham depois de 5 segundos sem pedido, e o nginx, depois de 75. Quem vai fechar avisa com `Connection: close` na última resposta.

Sobra uma corrida. O servidor decide fechar a conexão parada no mesmo instante em que o cliente manda um pedido por ela, e os dois se cruzam no caminho. O cliente vê a conexão cair sem resposta e não sabe se o pedido foi lido. É o caso do capítulo anterior: ele repete sozinho o que é idempotente, numa conexão nova, e não repete um `POST`.

O exercício HTTP 7 · Conexão persistente é essa conexão. A dificuldade está em separar os pedidos: o que sobra depois de um é o começo do próximo.

## Para ver

Suba um servidor de uma linha num terminal:

```console
$ node -e "require('http').createServer((q, r) => r.end('oi de ' + q.url + '\n')).listen(8099)"
```

Noutro, o `curl` com duas URLs do mesmo servidor usa uma conexão só, e o `-v` conta (aqui, só as linhas da conexão e os corpos):

```console
$ curl -sv http://127.0.0.1:8099/a http://127.0.0.1:8099/b
* Connected to 127.0.0.1 (127.0.0.1) port 8099
* Connection #0 to host 127.0.0.1 left intact
oi de /a
* Re-using existing http: connection with host 127.0.0.1
* Connection #0 to host 127.0.0.1 left intact
oi de /b
```

E o `nc` faz pipelining à mão: dois pedidos colados numa escrita só, e as duas respostas voltam na ordem. A primeira traz `Keep-Alive: timeout=5`, o prazo do Node para uma conexão parada, e a segunda, `Connection: close`.

```console
$ printf 'GET /a HTTP/1.1\r\nHost: web\r\n\r\nGET /b HTTP/1.1\r\nHost: web\r\nConnection: close\r\n\r\n' | nc 127.0.0.1 8099
```
