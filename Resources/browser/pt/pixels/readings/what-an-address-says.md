## As partes de um endereço

O clique chegou a um `<a>`, e o `href` dele diz para onde ir. O que está escrito ali costuma ser só um pedaço, como `mosaic.html`, e o navegador precisa de um endereço completo para buscar alguma coisa. Um endereço completo tem até seis partes:

| Parte | Em `http://pocket.test:8080/historia/css.html?v=2#fim` | O que diz |
|---|---|---|
| esquema | `http` | como falar com o servidor |
| host | `pocket.test` | com qual máquina falar |
| porta | `8080` | em qual porta dela |
| caminho | `/historia/css.html` | o que pedir |
| query | `v=2` | parâmetros do pedido |
| fragmento | `fim` | em que ponto da página parar |

O padrão ainda aceita um usuário e uma senha antes do host, como em `http://ana:segredo@pocket.test/`. Quase nenhum link os usa, e o curso não lê endereços com eles.

Cada esquema tem uma **porta padrão**, 80 no `http` e 443 no `https`, e ela não se escreve. `http://a.test:80/` e `http://a.test/` são o mesmo endereço, e o navegador guarda sempre o segundo. Sem isso, um link já visitado pareceria novo só por causa da porta.

O **fragmento** é a única parte que não sai do computador. O pedido ao servidor leva o caminho e a query, e quem rola a página até o `fim` é o navegador, depois que ela chegou (RFC 9110, seção 7.1). Por isso clicar em `#fim` na página atual não busca nada.

O esquema, o host e a porta juntos são a **origem**. É por ela que o navegador decide o que uma página pode ver de outra: `http://a.test` e `https://a.test` são origens diferentes, e o script de uma não lê o conteúdo da outra.

## Relativo a quê

Um endereço que não diz tudo é **relativo**, e o que falta vem do endereço da página em que ele está. Assim um site inteiro pode mudar de host sem que os links de dentro dele mudem. A regra é ler o link da esquerda para a direita: a partir da primeira parte que ele traz, tudo é dele; o que vem antes é da página.

```figure url-resolve
O endereço da página empresta o que falta ao link. A cor mostra de onde cada parte veio, e o que está riscado ficou para trás.
```

O caminho é a única parte que se mistura. O da página perde o que vem depois da última `/`, e o do link entra no lugar. A partir de `http://pocket.test/historia/css.html?v=2#fim`:

| Link | Resultado |
|---|---|
| `mosaic.html` | `http://pocket.test/historia/mosaic.html` |
| `../index.html` | `http://pocket.test/index.html` |
| `../../../index.html` | `http://pocket.test/index.html` |
| `/index.html` | `http://pocket.test/index.html` |
| `?v=3` | `http://pocket.test/historia/css.html?v=3` |
| `#topo` | `http://pocket.test/historia/css.html?v=2#topo` |
| vazio | `http://pocket.test/historia/css.html?v=2` |
| `//outro.test/x` | `http://outro.test/x` |

Um segmento `..` tira o anterior, e um `.` não faz nada. Na raiz não há o que tirar, e os `..` que sobram somem em silêncio: nenhum caminho sobe acima de `/`. A query da página só fica quando o link não traz caminho nem query, e o fragmento dela não fica nunca.

A barra do fim muda tudo. Em `/historia/`, o último segmento é vazio, e `mosaic.html` entra dentro de `historia`. Em `/historia`, o último segmento é `historia`, e o mesmo link leva a `/mosaic.html`. É por isso que tantos servidores redirecionam o segundo endereço para o primeiro.

## Letras que não cabem num endereço

Um endereço só leva caracteres do ASCII, e alguns deles já têm função: um `?` no nome de um arquivo começaria a query. O que não pode aparecer é escrito em `%` e dois dígitos hexadecimais, um grupo para cada byte do caractere em UTF-8. O `á` tem dois bytes, `C3` e `A1`, e `página.html` vira `p%C3%A1gina.html`.

Cada parte tem a própria lista do que codificar. O `?` precisa virar `%3F` no caminho e pode ficar como está na query, que já começou. As aspas, `<` e `>` são codificadas em todas, porque um endereço costuma ser copiado para dentro de um HTML.

O padrão trata `%2e` como um ponto, e `%2e%2e/` sobe um diretório igual a `../`. Isso já foi a porta de entrada de muitos ataques. Um servidor que procura `..` no texto do pedido, não acha e só depois decodifica o caminho entrega um arquivo de fora da pasta do site: é a **travessia de caminho**. A defesa é resolver primeiro e conferir depois.

## O histórico é uma lista e um lugar

O navegador guarda os endereços visitados numa lista, e guarda também em que ponto dela você está. Voltar e avançar mudam só o ponto. Uma visita nova corta tudo o que vem depois dele e põe a página nova no fim.

```figure history-stack
O histórico é uma lista e um lugar nela. Volte duas vezes e visite outra página: o que estava à frente se perde.
```

O corte é uma escolha. Guardar os dois caminhos daria uma árvore, e um botão de avançar não saberia qual ramo seguir. A lista perde uma parte da história para que os dois botões tenham sempre uma resposta só.
