## Não pedir de novo

A página inicial de um site usa uma folha de estilo de 48 KB. Você abre dez páginas, e o arquivo é o mesmo nas dez. Buscá-lo a cada vez custa 480 KB e dez idas e voltas, para receber bytes que o navegador já tinha.

O **cache** é a cópia guardada de uma resposta, com um prazo. Quem decide o prazo é o servidor, no campo `Cache-Control`: `max-age=60` diz que a resposta vale por 60 segundos. Enquanto a idade da cópia for menor que isso, ela está **fresca**, e o navegador a usa sem mandar nada pela rede. Depois, está **vencida**.

Se o servidor não disser prazo nenhum, o cache pode inventar um. A RFC 9111, seção 4.2.2, sugere um décimo do tempo desde a última mudança do arquivo. É daí que vem o site que "não atualiza": ninguém disse por quanto tempo a cópia valia.

## Perguntar sem baixar

Uma cópia vencida não vai para o lixo, porque na maior parte das vezes o arquivo continua igual. Basta perguntar. Junto com a resposta, o servidor manda uma **etiqueta** da versão, a `ETag`, em geral um hash do conteúdo. O navegador guarda a etiqueta e, quando a cópia vence, faz um **pedido condicional**: `If-None-Match: "v1"`, ou "mande, a não ser que ainda seja a v1".

```figure conditional-get
Avance o relógio e peça de novo: fresco nem sai, vencido pergunta, mudado baixa.
```

Se nada mudou, volta um `304 Not Modified`: 68 bytes de cabeçalhos, sem corpo, no lugar de 48.105. O prazo recomeça. Se mudou, volta um 200 comum, com a versão nova. O 304 economiza bytes, e não a ida e volta: numa rede com RTT de 200 ms, perguntar por dez arquivos ainda demora.

## As palavras do Cache-Control

- `max-age=60`: vale por 60 segundos.
- `no-cache`: pode guardar, mas pergunte **sempre** antes de usar. O nome engana.
- `no-store`: não guarde. É o que serve para um extrato de banco.
- `private`: só o navegador guarda; um cache no meio do caminho, dividido por muita gente, não.

Esquecer o `private` é um dos erros mais caros que existem. Entre os clientes e o servidor costuma haver um cache compartilhado, uma CDN. Se a página "Minha conta" sai dizendo que pode ser guardada, a CDN guarda a do primeiro que pedir e a entrega aos outros.

Um cache acha a cópia pela URL. Quando a mesma URL tem mais de uma resposta possível, como a versão comprimida e a comum, o servidor avisa com `Vary: Accept-Encoding`: esse campo do pedido também faz parte da chave.

## Um prazo de um ano

Prazo curto gasta pedidos; prazo longo mostra versão velha. A figura mostra o problema: depois de publicar, ninguém avisa os navegadores, e a cópia antiga continua fresca até vencer.

A saída é não mudar o arquivo, e sim o nome. O arquivo se chama `app.3f9a1c.css`, com um hash do conteúdo no nome, e sai com `Cache-Control: max-age=31536000, immutable`: um ano, e sem perguntar nem quando a página é recarregada (RFC 8246). Uma versão nova é outro nome, que nenhum cache tem. Só o HTML, que aponta para os nomes, precisa ser conferido sempre, e ele sai com `no-cache`.

## Cookies: lembrar quem é

O protocolo não tem memória, e o cookie é o jeito de dar uma a ele: o servidor manda um valor uma vez, e o navegador o devolve em cada pedido seguinte. O servidor escreve `Set-Cookie: sid=8f2c`, e dali em diante todo pedido àquele site leva `Cookie: sid=8f2c`. O carrinho e o login ficam no servidor; o `sid` é só a chave deles. Por isso quem rouba o cookie entra na conta sem precisar da senha.

Três atributos fecham três caminhos para esse roubo:

| Atributo | O que impede |
|---|---|
| `Secure` | o cookie viajar às claras, por HTTP sem TLS |
| `HttpOnly` | um script injetado na página ler o cookie |
| `SameSite=Lax` | outro site mandar um formulário em seu nome, com o seu cookie junto (CSRF) |

Um cookie de sessão sai com os três: `Set-Cookie: sid=8f2c; Secure; HttpOnly; SameSite=Lax; Path=/`. Os dois primeiros estão na RFC 6265. O `SameSite` veio depois, os navegadores já o seguem, e alguns tratam como `Lax` o cookie que não diz nada.

O cookie vai em **todo** pedido, até no de uma imagem. Um cookie de 1 KB numa página com 60 arquivos são 60 KB de envio que ninguém vê. É mais um motivo para guardar no servidor e mandar só a chave.

## Para ver

O `curl` guarda e confere a etiqueta. A primeira busca baixa o texto da RFC sobre cache; a segunda pergunta e não baixa nada:

```console
$ U=https://www.rfc-editor.org/rfc/rfc9111.txt
$ curl -s --etag-save tag.txt -o rfc.txt -w '%{http_code} %{size_download}\n' $U
200 84477
$ curl -s --etag-compare tag.txt -o rfc2.txt -w '%{http_code} %{size_download}\n' $U
304 0
```

No navegador, abra as ferramentas de desenvolvedor na aba de rede e recarregue uma página: os 304 e os "do cache" são este capítulo acontecendo.
