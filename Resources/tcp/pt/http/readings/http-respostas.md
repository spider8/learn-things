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

## O tipo do corpo

O `Content-Type` diz como interpretar os bytes, com um tipo MIME: `text/html`, `text/plain`, `application/json`, `image/png`. Para texto, um parâmetro diz a codificação: `text/html; charset=utf-8`. O cliente não deve adivinhar pelo conteúdo, e o cabeçalho `X-Content-Type-Options: nosniff` pede ao navegador que nem tente.

## Onde a resposta acaba

Uma resposta tem três jeitos de dizer onde termina, na ordem da RFC 9112, seção 6.3:

- `Transfer-Encoding: chunked`: o corpo acaba no pedaço de tamanho zero.
- `Content-Length`: o corpo tem esse número de bytes.
- Nenhum dos dois: o corpo vai até o servidor fechar a conexão.

Algumas respostas nunca têm corpo, digam o que disserem os cabeçalhos: as respostas a um `HEAD`, e as com código 1xx, 204 ou 304.

O último jeito, o mais antigo, é o do HTTP/0.9, e tem um defeito: um fechamento por falha na rede parece igual a uma resposta completa. O nosso servidor manda `Content-Length` (ou chunked) **e** fecha, com `Connection: close`. Assim o cliente sabe o tamanho e ainda tem o FIN como sinal de que não vem mais nada.

## Conexões que ficam abertas

Sem `Connection: close`, o HTTP/1.1 mantém a conexão aberta depois da resposta, à espera do próximo pedido. Isso poupa um handshake por pedido, que numa rede com 100 ms de ida e volta é bastante. O preço é que cada resposta precisa dizer exatamente onde acaba, porque o fim da conexão deixa de ser um sinal.

Dá para mandar vários pedidos sem esperar as respostas, o *pipelining*, mas as respostas têm que voltar na ordem dos pedidos. Uma resposta lenta segura todas as de trás, o bloqueio no começo da fila (*head-of-line blocking*). Na prática os navegadores abriam até seis conexões por servidor, em vez de usar pipelining, e o HTTP/2 foi feito para resolver isso.
