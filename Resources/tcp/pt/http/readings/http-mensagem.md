## A linha de pedido

`método SP alvo SP versão CRLF`. Três partes, dois espaços, um CRLF.

O **método** diz a intenção. A RFC 9110 define oito, e a RFC 5789 acrescentou o `PATCH`:

- `GET` pede uma representação do recurso, e `HEAD` pede só os cabeçalhos dela.
- `POST` entrega dados para o recurso processar: um formulário, um pedido de compra.
- `PUT` substitui o recurso inteiro, `PATCH` muda uma parte, `DELETE` remove.
- `OPTIONS` pergunta o que o servidor aceita, `TRACE` ecoa o pedido, `CONNECT` abre um túnel (o que um proxy faz com HTTPS).

Dois adjetivos importam. Um método **seguro** não muda nada no servidor: `GET`, `HEAD`, `OPTIONS` e `TRACE`. Um método **idempotente** pode ser repetido sem efeito extra: os seguros, mais `PUT` e `DELETE`. É por isso que um navegador repete um `GET` que falhou sem perguntar, mas pergunta antes de reenviar um formulário.

O **alvo** costuma ser um caminho com consulta, `/notes?tag=tcp`, a *origin-form*. Um pedido a um proxy usa a URL inteira (`http://web/notes`), o `CONNECT` usa `host:porta`, e o `OPTIONS` pode usar `*`, que quer dizer o servidor todo. O nosso parser aceita qualquer alvo não vazio e deixa a interpretação para a aplicação.

## Os campos

Depois da linha de pedido vem uma linha por campo. O nome é um *token*: letras, dígitos e alguns símbolos, sem espaço. O valor vai depois dos dois-pontos, e o espaço em volta dele não conta. Nomes não diferenciam maiúsculas, e um campo repetido equivale a uma lista separada por vírgulas. A exceção conhecida é o `Set-Cookie`, das respostas, que não pode ser juntado.

Um campo é obrigatório no HTTP/1.1: o `Host`. Com ele, um servidor num único IP atende vários sites, porque sabe qual foi pedido. A RFC 9112 manda responder 400 a um pedido HTTP/1.1 sem `Host`; o nosso servidor deixa essa regra de fora, porque os testes ficam mais curtos sem ela, e ela é um bom exercício depois.

Alguns campos que aparecem em quase todo pedido:

- `User-Agent`: quem está pedindo, `curl/8.7.1` ou um navegador.
- `Accept`: que tipos de resposta servem, `*/*` para qualquer um.
- `Content-Type` e `Content-Length`: o tipo e o tamanho do corpo, quando há um.

## Quando o parser é a fronteira

Uma regra aparentemente pequena da RFC 9112, seção 5.1, diz que não pode haver espaço entre o nome do campo e os dois-pontos, e que o servidor deve responder 400 a quem manda isso. A razão é o **request smuggling**.

Entre o cliente e a aplicação costuma haver um proxy reverso, e os dois leem o mesmo fluxo de bytes. Se o proxy entende `Content-Length : 40` como um campo e a aplicação o ignora, eles discordam sobre onde o corpo acaba. Os bytes que o proxy acha que são corpo, a aplicação lê como um segundo pedido, que nunca passou pelas regras do proxy. Foi assim que pedidos "contrabandeados" contornaram autenticação em sistemas reais.

A defesa é rejeitar tudo o que for ambíguo em vez de adivinhar. Pelo mesmo motivo, um pedido com `Content-Length` e `Transfer-Encoding` ao mesmo tempo deve ser tratado como erro: a RFC ainda deixa o servidor seguir só o `Transfer-Encoding`, mas o obriga a fechar a conexão depois de responder. Dois `Content-Length` diferentes são sempre erro.

## O tamanho do corpo

A RFC 9112, seção 6.3, dá a ordem para saber onde o corpo de um pedido acaba:

- Com `Transfer-Encoding: chunked`, o corpo é a sequência de pedaços, e o último tem tamanho zero.
- Senão, com `Content-Length`, o corpo tem exatamente esse número de bytes.
- Senão, o pedido não tem corpo.

Não há uma quarta opção. Ao contrário de uma resposta, um pedido não pode dizer "leia até eu fechar": sem tamanho e sem chunked, o corpo é vazio. O nosso `RequestParser` implementa os dois últimos casos; um `POST` em chunked é raro vindo de um navegador.
