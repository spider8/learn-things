## Dois trabalhos atrás de uma barra de endereço

Você digita um endereço, aperta Enter, e um instante depois há uma página. No meio, o navegador faz dois trabalhos diferentes. O primeiro **busca**: transforma o endereço numa conexão e a conexão em bytes. O segundo **renderiza**: transforma esses bytes em pixels e, quando você clica, transforma um pixel de volta num link.

O segundo trabalho é o **motor de renderização**. O do Safari é o WebKit, o do Chrome é o Blink, que começou como uma cópia do WebKit, e o do Firefox é o Gecko. Este curso constrói um, peça por peça, em TypeScript. A busca tem o seu próprio curso: o de TCP vai do byte ao roteador e chega a um servidor HTTP.

## As etapas

O motor é uma fila de etapas, e cada uma lê só o que a anterior produziu:

```
URL          ─busca─▶  bytes  ─decodifica─▶  caracteres
caracteres   ─tokeniza─▶  tokens  ─monta─▶  árvore DOM
texto CSS    ─analisa─▶  regras  ─casa e cascateia─▶  um estilo por elemento
árvore, estilo ─caixas─▶  árvore de caixas  ─layout─▶  posições e linhas
caixas       ─pinta─▶  lista de pintura  ─desenha─▶  pixels
clique x, y  ─teste de clique─▶  elemento  ─link─▶  a próxima URL
```

Acompanhe uma página pequena por elas:

```html
<!doctype html>
<style>p { color: navy }</style>
<p>Hello, <b>world</b>!</p>
```

O **tokenizador** corta os caracteres em tokens: `<!DOCTYPE html>`, uma quebra de linha, `<style>`, o texto `p { color: navy }`, `</style>`, uma quebra de linha, `<p>`, `Hello, `, `<b>`, `world`, `</b>`, `!` e `</p>`. As aspas, o `&amp;` e os fins de linha se resolvem aqui, e nenhuma etapa depois os vê de novo.

O **construtor da árvore** transforma os tokens no DOM, a árvore que os scripts de uma página percorrem. A página nunca escreveu `<html>`, `<head>` nem `<body>`, e a árvore tem os três assim mesmo: o `style` vai para o head, o parágrafo para o body, e o `b` fica dentro do `p`, entre dois textos.

O **parser de CSS** lê `p { color: navy }` como uma regra, e a **cascata** decide cada propriedade de cada elemento. O parágrafo é azul-marinho por causa da regra da página. O `b` é azul-marinho porque a cor é herdada, e negrito porque o navegador tem a sua própria folha de estilo, que diz `b { font-weight: bolder }`.

O **layout** cria uma caixa para cada elemento exibido e a posiciona. O parágrafo é um bloco, da largura da página menos as margens. O texto dele é medido palavra por palavra e quebrado em linhas que cabem nessa largura.

A **pintura** percorre as caixas e escreve uma lista de pintura: desenhe `Hello, ` em x 8, linha de base 30, em Times de 16 px, azul-marinho; desenhe `world` em 51,55, em negrito; desenhe `!`. Um desenhista à parte transforma a lista em pixels.

O **teste de clique** faz o caminho de volta. Dado o ponto de um clique, ele acha o elemento mais fundo pintado ali. Se esse elemento está dentro de um link, a **navegação** resolve o link a partir da URL da página, e o histórico lembra onde você estava, para o Voltar funcionar.

## O que cada peça ganha de graça

Como cada etapa lê só a anterior, qualquer etapa pode ser trocada. É assim que o curso funciona: toda peça começa sendo a de referência, e quando a sua passa nos testes ela toma o lugar da de referência. O motor funciona desde o primeiro minuto, e dá para começar por qualquer peça. O seu tokenizador alimenta o construtor da árvore de referência, e os testes conferem o que sai lá do outro lado.

## O que este curso deixa de fora

O motor renderiza um subconjunto escolhido de propósito, pequeno o bastante para ser construído e grande o bastante para ser honesto:

- **HTML:** sem formulários, tabelas, imagens, scripts e frames. O tokenizador ainda lê `<script>` direito, porque saber pular um script faz parte de ler uma página.
- **CSS:** `display` (block, inline e none), margens, padding, bordas sólidas, largura, altura, cores, cinco famílias de fonte com negrito e itálico, `line-height` e `text-align`. Sem floats, posicionamento, flex, grid ou transformações. Margens, padding e bordas só valem em blocos, e a folha do próprio navegador é curta: as listas não têm estilo nela, e `ul` e `li` correm na linha como um `span`.
- **Tudo em volta do motor:** a rede, um motor de JavaScript, as abas e o compositor que faz a página rolar macio. O último capítulo diz onde cada um é explicado.

## O WebKit é o juiz

As posições, os tamanhos e os estilos que os testes esperam foram conferidos com o WebKit. Muitos testes trazem casos gravados dele: os elementos que ele montou a partir de uma página, as caixas que posicionou, onde quebrou cada linha e que elemento achou embaixo de um ponto. Quando um teste diz que uma palavra começa em x 51,546875, foi ali que o WebKit a pôs.

Bater com um motor de verdade até a fração de pixel pede cuidado em lugares inesperados. O WebKit faz o layout em unidades de 1/64 de pixel, então as larguras são cortadas nessa grade antes de ele decidir se uma palavra cabe. As fontes vêm de uma tabela medida das mesmas fontes do sistema que o WebKit usa, com kerning e ligaduras. Os capítulos apontam cada um desses detalhes onde ele importa.

## A primeira etapa

Tudo começa pelo tokenizador, porque todas as outras etapas querem algo que os caracteres não dão direto. O construtor da árvore quer saber que `<p class=big>` é uma tag de início chamada `p` com um atributo, e não treze caracteres em fila. O próximo checkpoint escreve isso.
