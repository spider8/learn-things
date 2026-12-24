## Uma linguagem sem mensagens de erro

Escreva `<p>um<div>dois</div></p>` numa página e abra. Não aparece erro, nem aviso num canto, nem tela em branco: o navegador mostra "um" e "dois" em duas linhas e segue em frente. Por trás desse silêncio há uma regra escrita até o último caso. A árvore que ele monta tem um parágrafo vazio no fim, e é a especificação que manda, e por isso os navegadores concordam:

```figure forgiving-tree
A árvore dessa linha. O `html`, o `head` e o `body` ninguém escreveu; o `div` é irmão do primeiro `p`, e não filho dele; e o `</p>` do fim deixou um `p` vazio depois do `div`.
```

Os testes do construtor da árvore escrevem essa mesma árvore como texto: um nó por linha, dois espaços a cada nível, `<p>` para um elemento e `"um"` para um texto.

O `div` fechou o parágrafo, porque um parágrafo não pode conter um bloco. O `</p>` do fim não achou parágrafo aberto, e a regra para um `</p>` sem nada para fechar é criar um vazio e fechá-lo na hora. Ninguém escreveria isso de propósito. Está na especificação porque as páginas faziam isso, e os navegadores precisavam concordar sobre o que mostrar.

## O caminho que não foi seguido

Por alguns anos pareceu que a web iria pelo outro lado. O XML, publicado em 1998, tem uma regra simples para erros: o primeiro para a leitura. O XHTML 1.0, de 2000, era o HTML reescrito como XML, e uma página servida como XHTML que esquece um `</li>` para no erro. O WebKit faz isso até hoje: mostra uma caixa com o erro e só a parte da página que veio antes dele.

Os autores não queriam isso, e os leitores também não. O Internet Explorer, até a versão 8, nem mostrava uma página servida como XHTML, e por isso as páginas que se diziam XHTML eram escritas para funcionar também como HTML e servidas como HTML comum, e os navegadores as liam com o parser tolerante de qualquer jeito. Em 2004, Apple, Mozilla e Opera criaram o WHATWG para escrever o que os navegadores de fato faziam com o HTML, erros incluídos. O algoritmo de análise dele virou parte do HTML5, e o W3C parou o trabalho no XHTML 2 em 2009.

A ideia que venceu é que **toda sequência de caracteres é uma página.** A especificação não diz "isto é inválido, faça o que quiser". Para cada estado e cada caractere ela diz o que acontece depois, e para a maioria dos erros também dá nome a um erro de análise, que um validador aponta e um navegador ignora.

## Duas máquinas

O parser são duas máquinas, uma alimentando a outra. O tokenizador, a primeira peça que você vai escrever, é a primeira. A segunda é o **construtor da árvore**, e ela guarda duas coisas:

- **A pilha de elementos abertos.** Uma tag de início cria um elemento, acrescenta-o como filho do elemento do topo da pilha e o empilha. Uma tag de fim desempilha elementos até tirar o que tem o nome dela. O texto vai para o que estiver no topo.
- **O modo de inserção**, que diz onde o parser está na página: antes do `html`, no `head`, depois do `head`, no `body`, depois do `body`. O mesmo token quer dizer coisas diferentes em modos diferentes. Um `<title>` antes do body vai para o head; uma letra antes do body o abre.

Os elementos implícitos saem dos modos. Uma página que começa com `Olá` está no primeiro modo, em que texto precisa de um `html`, e o parser cria um. Em "antes do head" o mesmo texto precisa de um `head`; em "depois do head", de um `body`. Cada modo acrescenta o elemento que o seguinte espera, e o texto cai num body que a página nunca escreveu.

## As regras que fecham coisas

Quase toda a tolerância acontece quando um elemento começa ou termina:

- **Alguns elementos fecham um parágrafo.** Um `div`, uma lista, um título, o `hr` e os outros blocos fecham um `p` aberto antes de começar, e por isso `<p>a<div>` dá dois irmãos.
- **Um item novo fecha o antigo.** `<li>a<li>b` são dois itens. Um item de uma lista de fora continua aberto, porque a busca pelo item antigo para num `ul` ou num `ol`.
- **Elementos vazios nunca ficam abertos.** `br`, `img`, `hr`, `meta`, `link` e mais alguns entram e saem da pilha na hora. `<br/>` e `<br>` são a mesma coisa, e `</br>` é lido como `<br>`.
- **Uma tag de fim precisa de um elemento aberto.** `</span>` sem `span` aberto é ignorado. A tag de fim de um bloco, como o `</div>` de `<div><p><span>a</div>`, fecha no caminho tudo o que está aberto dentro dele. A de um elemento como o `span` não passa por um elemento "especial", e os blocos são especiais: em `<span>a<div>b</span>` o `</span>` para no `div` e não faz nada.

## O que o curso deixa de fora

O construtor completo tem mais de vinte modos de inserção, e o curso escreve sete: os cinco acima, mais o de antes do `head` e o de depois do `html`. Os outros servem a conteúdo que o curso não desenha:

- **Tabelas.** Texto dentro de uma `table` mas fora de uma célula é tirado dali e posto antes da tabela, uma regra chamada *foster parenting*.
- **Elementos de formatação.** `<p><b>x<p>y` deixa o `y` em negrito: `b`, `i`, `a` e os outros elementos de formatação ficam lembrados numa segunda lista e são reabertos depois que um bloco os fecha, e assim o segundo parágrafo ganha um `b` só dele. O algoritmo que resolve uma tag de fim fora de ordem é a "agência de adoção", uma das partes mais intrincadas do parser: para `<b><p>x</b>y` ele deixa um `b` vazio antes do parágrafo e outro em volta do `x` dentro dele, com o `y` fora dos dois.
- **Formulários, `template`, frames, e SVG e MathML**, que trazem regras e espaços de nomes próprios.
- **Scripts.** Um `<script>` pode chamar `document.write` e acrescentar caracteres à entrada enquanto ela é analisada.

Os testes do html5lib que conferem a sua árvore são filtrados pelos elementos que o curso conhece. Dentro desse conjunto, a sua árvore tem de bater com a que a suíte espera, linha por linha. Os exemplos deste capítulo também foram abertos no WebKit, que montou essas mesmas árvores.
