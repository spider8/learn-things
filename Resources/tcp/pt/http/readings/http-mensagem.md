## A linha de pedido

`método SP alvo SP versão CRLF`. Três partes, dois espaços, um CRLF.

O **método** diz a intenção. A RFC 9110 define oito, e a RFC 5789 acrescentou o `PATCH`:

- `GET` pede uma representação do recurso, e `HEAD` pede só os cabeçalhos dela.
- `POST` entrega dados para o recurso processar: um formulário, um pedido de compra.
- `PUT` substitui o recurso inteiro, `PATCH` muda uma parte, `DELETE` remove.
- `OPTIONS` pergunta o que o servidor aceita, `TRACE` ecoa o pedido, `CONNECT` abre um túnel (o que um proxy faz com HTTPS).

Dois adjetivos importam. Um método **seguro** não pede nenhuma mudança no servidor: `GET`, `HEAD`, `OPTIONS` e `TRACE`. Um método **idempotente** pode ser repetido sem efeito extra: os seguros, mais `PUT` e `DELETE`. A próxima seção mostra por que isso importa.

O **alvo** costuma ser um caminho com consulta, `/notes?tag=tcp`, a *origin-form*. Um pedido a um proxy usa a URL inteira (`http://web/notes`), o `CONNECT` usa `host:porta`, e o `OPTIONS` pode usar `*`, que quer dizer o servidor todo. O nosso parser aceita qualquer alvo não vazio e deixa a interpretação para a aplicação.

## Quando a resposta não chega

ana manda `POST /pedidos` e a conexão cai antes da resposta. Há duas histórias possíveis: o `POST` se perdeu no caminho, ou web registrou a compra e foi a resposta que se perdeu. Do lado de ana, as duas são iguais. O TCP não ajuda: um ack diz que os bytes chegaram à máquina, e não que a aplicação fez alguma coisa com eles.

```figure lost-response
A mesma resposta perdida, com três pedidos. Só um deles compra duas vezes quando ana tenta de novo.
```

Com um método idempotente, ana repete sem medo: o segundo `PUT` deixa tudo como o primeiro deixou. É do **efeito** que a palavra fala, e não da resposta: o segundo `DELETE` pode devolver 404, e o recurso continua apagado do mesmo jeito. Por isso o navegador repete sozinho um `GET` que falhou e pergunta antes de reenviar um formulário.

Para um `POST` que não pode acontecer duas vezes, como um pagamento, as APIs pedem uma **chave de idempotência**: um número sorteado pelo cliente, igual nas repetições. O servidor guarda a resposta de cada chave e, se a vê de novo, devolve a guardada. A garantia sai do servidor, e não do HTTP, que não tem esse campo.

## Os campos

Depois da linha de pedido vem uma linha por campo. O nome é um *token*: letras, dígitos e alguns símbolos, sem espaço. O valor vai depois dos dois-pontos, e o espaço em volta dele não conta. Nomes não diferenciam maiúsculas, e um campo repetido equivale a uma lista separada por vírgulas. A exceção conhecida é o `Set-Cookie`, das respostas, que não pode ser juntado: o valor dele já tem vírgula, na data de `Expires=Wed, 09 Jun 2027 10:18:14 GMT`.

Um campo é obrigatório no HTTP/1.1: o `Host`. Com ele, um servidor num único IP atende vários sites, porque sabe qual foi pedido. A RFC 9112 manda responder 400 a um pedido HTTP/1.1 sem `Host`; o servidor do checkpoint 6 deixa essa regra de fora, para os testes ficarem curtos, e a conexão do checkpoint 7 a cobra.

Alguns campos que aparecem em quase todo pedido:

- `User-Agent`: quem está pedindo, `curl/8.7.1` ou um navegador.
- `Accept`: que tipos de resposta servem, `*/*` para qualquer um.
- `Content-Type` e `Content-Length`: o tipo e o tamanho do corpo, quando há um.

## Quando o parser é a fronteira

Uma regra aparentemente pequena da RFC 9112, seção 5.1, diz que não pode haver espaço entre o nome do campo e os dois-pontos, e que o servidor deve responder 400 a quem manda isso. A razão é o **request smuggling**.

Entre o cliente e a aplicação costuma haver um proxy reverso, e os dois leem o mesmo fluxo de bytes. O proxy manda por **uma** conexão com a aplicação os pedidos de muitos clientes, um atrás do outro. Se os dois discordam de onde um corpo acaba, os bytes que o proxy acha que são corpo, a aplicação lê como o começo de outro pedido, que nunca passou pelas regras do proxy. Foi assim que pedidos "contrabandeados" contornaram autenticação em sistemas reais.

O exemplo clássico manda dois tamanhos ao mesmo tempo. Por `Content-Length: 29`, o corpo são 29 bytes. Por `Transfer-Encoding: chunked`, ele acaba no pedaço de tamanho zero, que são os 5 primeiros. A diferença, 24 bytes, é o começo de um `GET /admin`:

```figure request-smuggling
Os mesmos bytes, lidos por dois programas. Quando discordam de onde o corpo acaba, sobra um pedido que ninguém conferiu.
```

A última linha do contrabando, `X: `, fica sem CRLF de propósito. O próximo pedido naquela conexão é de outro cliente, e a primeira linha dele cola ali e vira o valor de um campo qualquer. O resto dos cabeçalhos dele, com o cookie e tudo, passa a valer para o `GET /admin`.

Nenhum dos dois programas está com defeito sozinho; o defeito é discordarem. Por isso a defesa é rejeitar tudo o que for ambíguo em vez de adivinhar. Um pedido com os dois campos deve ser tratado como erro: a RFC ainda deixa o servidor seguir só o `Transfer-Encoding`, mas o obriga a fechar a conexão depois de responder. Dois `Content-Length` diferentes são sempre erro.

A mesma família tem um ataque no sentido contrário. Se a aplicação copia para um cabeçalho um texto que veio do usuário, e o texto traz um CRLF, o que vem depois vira outro cabeçalho, ou uma resposta inteira: é o *response splitting*. A RFC 9110, seção 5.5, manda recusar CR, LF e NUL num valor, ou trocar cada um por um espaço. As nossas peças não fazem essa conferência; um servidor de verdade faz, ao ler e ao escrever.

## O tamanho do corpo

A RFC 9112, seção 6.3, dá a ordem para saber onde o corpo de um pedido acaba:

- Com `Transfer-Encoding: chunked`, o corpo é a sequência de pedaços, e o último tem tamanho zero.
- Senão, com `Content-Length`, o corpo tem exatamente esse número de bytes.
- Senão, o pedido não tem corpo.

Não há uma quarta opção. Ao contrário de uma resposta, um pedido não pode dizer "leia até eu fechar": sem tamanho e sem chunked, o corpo é vazio. As respostas têm uma pergunta antes dessas e uma saída a mais no fim, e o próximo capítulo trata delas:

```figure body-length
Onde o corpo acaba: ligue os cabeçalhos e siga a decisão. Só uma resposta pode acabar quando a conexão fecha.
```

A ordem importa. Quem olhasse primeiro o `Content-Length` leria 29 bytes onde a regra manda parar no quinto, que é a discordância da seção anterior. O nosso `RequestParser` implementa os dois últimos casos; um `POST` em chunked é raro vindo de um navegador, e a conexão do checkpoint 7 o recusa.
