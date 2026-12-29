## Dois trabalhos atrás de uma barra de endereço

Você digita um endereço, aperta Enter, e um instante depois há uma página. No meio, o navegador faz dois trabalhos diferentes. O primeiro **busca**: transforma o endereço numa conexão e a conexão em bytes. O segundo **renderiza**: transforma esses bytes em pixels e, quando você clica, transforma um pixel de volta num link.

O segundo trabalho é o **motor de renderização**. O do Safari é o WebKit, o do Chrome é o Blink, que começou como uma cópia do WebKit, e o do Firefox é o Gecko. Este curso constrói um, peça por peça, em TypeScript. A busca tem o seu próprio curso: o de TCP vai do byte ao roteador e chega a um servidor HTTP.

## As etapas

O motor é uma fila de etapas. Cada uma lê só o que as anteriores já produziram, e nenhuma volta para mexer no que recebeu.

Acompanhe uma página pequena por elas:

```html
<!doctype html>
<style>p { color: navy }</style>
<p>Hello, <b>world</b>!</p>
```

```figure url-to-pixel
O que cada etapa entrega à seguinte. Escolha um pedaço da página e siga-o: o `<style>` some antes das caixas, e o `<html>`, que ninguém escreveu, nasce na árvore.
```

Antes da primeira etapa, os bytes viram caracteres. A rede entrega números de 0 a 255, e os mesmos números são letras diferentes conforme a **codificação**: `C3 A9` é `é` em UTF-8 e `Ã©` em windows-1252, que é de onde vem o texto quebrado de tanta página antiga. O navegador decide por uma marca no começo do arquivo, a BOM; sem ela, pelo `charset` do cabeçalho `Content-Type`; e, sem ele, por um `<meta charset>` que procura nos primeiros 1024 bytes. O curso recebe a página já decodificada, e por isso nenhuma peça lê o `<meta charset="utf-8">` que as páginas do site trazem.

O **tokenizador** corta os caracteres em tokens: `<!DOCTYPE html>`, uma quebra de linha, `<style>`, o texto `p { color: navy }`, `</style>`, uma quebra de linha, `<p>`, `Hello, `, `<b>`, `world`, `</b>`, `!` e `</p>`. As aspas, o `&amp;` e os fins de linha se resolvem aqui, e nenhuma etapa depois os vê de novo.

O **construtor da árvore** transforma os tokens no DOM, a árvore que os scripts de uma página percorrem. A página nunca escreveu `<html>`, `<head>` nem `<body>`, e a árvore tem os três assim mesmo: o `style` vai para o head, o parágrafo para o body, e o `b` fica dentro do `p`, entre dois textos.

O **parser de CSS** lê `p { color: navy }` como uma regra, e a **cascata** decide cada propriedade de cada elemento. O parágrafo é azul-marinho por causa da regra da página. O `b` é azul-marinho porque a cor é herdada, e negrito porque o navegador tem a sua própria folha de estilo, que diz `b { font-weight: bolder }`.

O **layout** cria uma caixa para cada elemento exibido e a posiciona. O parágrafo é um bloco, da largura da página menos as margens. O texto dele é medido palavra por palavra e quebrado em linhas que cabem nessa largura.

A **pintura** percorre as caixas e escreve uma lista de pintura: desenhe `Hello, ` em x 8, linha de base 30, em Times de 16 px, azul-marinho; desenhe `world` em 51,55, em negrito; desenhe `!`. Um desenhista à parte transforma a lista em pixels.

O **teste de clique** faz o caminho de volta. Dado o ponto de um clique, ele acha o elemento mais fundo pintado ali. Se esse elemento está dentro de um link, a **navegação** resolve o link a partir da URL da página, e o histórico lembra onde você estava, para o Voltar funcionar.

## Quanto trabalho cada etapa tem

Estes são os números da página inicial do site de bolso, numa janela de 800 px, contados no motor do curso:

| Etapa | Recebe | Entrega |
|---|---|---|
| Tokenizador | 2.973 caracteres | 160 tokens |
| Árvore | 160 tokens | 44 elementos |
| Parser de CSS | duas folhas, a do navegador e a da página | 29 regras, com 56 seletores |
| Cascata | 44 elementos e 56 seletores | 44 estilos |
| Layout | 44 elementos com estilo | 65 caixas, com 161 pedaços de texto em 20 linhas |
| Pintura | 65 caixas | 197 itens na lista de pintura |

O tokenizador troca quase três mil caracteres por 160 tokens, e a árvore já trabalha com a segunda conta. Quase todas as etapas crescem junto com a página: o dobro de texto dá o dobro de tokens e o dobro de linhas. A cascata é a exceção, porque multiplica. Perguntar a cada elemento se cada seletor serve para ele daria 44 × 56 = 2.464 perguntas numa página pequena, e o capítulo sobre ler uma folha de estilo mostra o atalho que as reduz.

## Num navegador, as etapas não esperam a página inteira

O curso roda as etapas uma vez, com a página completa na mão. Um navegador não pode esperar tanto. O parser consome os bytes conforme eles chegam, a árvore é um documento válido a cada instante, e por isso o topo de uma página longa aparece antes de o fim ter chegado.

Duas coisas seguram essa corrida. Uma folha de estilo externa segura a **pintura**: sem ela, a página apareceria crua e mudaria de roupa um instante depois. Um `<script>` sem `defer` nem `async` segura o **parser**, porque um script pode chamar `document.write` e acrescentar caracteres bem ali, no meio do que ainda será lido.

## O doctype pede as regras do padrão

A primeira linha da página, `<!doctype html>`, não vira elemento nenhum. Ela é um pedido. Páginas dos anos 90 foram escritas contando com os defeitos dos navegadores da época, e corrigir os defeitos quebraria as páginas. A saída foi manter os dois comportamentos: sem o doctype, o navegador liga o **modo de compatibilidade**, em inglês *quirks mode*. Nele, por exemplo, a classe `.a` da folha casa com `class="A"`, e o `body` ocupa a altura toda da janela mesmo com uma linha de texto só.

O curso só tem o modo padrão. Por isso toda página de teste que vai ao WebKit para ser conferida começa com o doctype.

## O que cada peça ganha de graça

Como cada etapa só lê o que recebe, qualquer etapa pode ser trocada. É assim que o curso funciona: toda peça começa sendo a de referência, e quando a sua passa nos testes ela toma o lugar da de referência. O motor funciona desde o primeiro minuto, e dá para começar por qualquer peça. O seu tokenizador alimenta o construtor da árvore de referência, e os testes conferem o que sai lá do outro lado.

## O que este curso deixa de fora

O motor renderiza um subconjunto escolhido de propósito, pequeno o bastante para ser construído e grande o bastante para ser honesto:

- **HTML:** sem formulários, tabelas, imagens, scripts e frames. O tokenizador ainda lê `<script>` direito, porque saber pular um script faz parte de ler uma página.
- **CSS:** `display` (block, inline e none), margens, preenchimento (o padding), bordas sólidas, largura, altura, cores, cinco famílias de fonte com negrito e itálico, `line-height` e `text-align`. Sem floats, posicionamento, flex, grid ou transformações. Margens, preenchimento e bordas só valem em blocos, e a folha do próprio navegador é curta: as listas não têm estilo nela, e `ul` e `li` correm na linha como um `span`.
- **Tudo em volta do motor:** a rede, um motor de JavaScript, as abas e o compositor que faz a página rolar macio. O último capítulo diz onde cada um é explicado.

## O WebKit é o juiz

As posições, os tamanhos e os estilos que os testes esperam foram conferidos com o WebKit. Muitos testes trazem casos gravados dele: os elementos que ele montou a partir de uma página, as caixas que posicionou, onde quebrou cada linha e que elemento achou embaixo de um ponto. Quando um teste diz que uma palavra começa em x 51,546875, foi ali que o WebKit a pôs.

Bater com um motor de verdade até a fração de pixel pede cuidado em lugares inesperados. O WebKit faz o layout em unidades de 1/64 de pixel, então as larguras são cortadas nessa grade antes de ele decidir se uma palavra cabe. As fontes vêm de uma tabela medida das mesmas fontes do sistema que o WebKit usa, com kerning e ligaduras. Os capítulos apontam cada um desses detalhes onde ele importa.

## A primeira etapa

Tudo começa pelo tokenizador, porque todas as outras etapas querem algo que os caracteres não dão direto. O construtor da árvore quer saber que `<p class=big>` é uma tag de início chamada `p` com um atributo, e não treze caracteres em fila. O próximo capítulo mostra a máquina que faz esse corte, um caractere de cada vez.
