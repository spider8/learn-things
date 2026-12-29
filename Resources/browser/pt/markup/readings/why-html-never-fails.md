## Uma linguagem sem mensagens de erro

Escreva `<p>um<div>dois</div></p>` numa página e abra. Não aparece erro, nem aviso num canto, nem tela em branco: o navegador mostra "um" e "dois" em duas linhas e segue em frente. Por trás desse silêncio há uma regra escrita até o último caso. A árvore que ele monta tem um parágrafo vazio no fim, e é a especificação que manda, e por isso os navegadores concordam:

```figure forgiving-tree
A árvore dessa linha. O `html`, o `head` e o `body` ninguém escreveu; o `div` é irmão do primeiro `p`, e não filho dele; e o `</p>` do fim deixou um `p` vazio depois do `div`.
```

Os testes do construtor da árvore escrevem essa mesma árvore como texto: um nó por linha, dois espaços a cada nível, `<p>` para um elemento e `"um"` para um texto.

O `div` fechou o parágrafo, porque um parágrafo não pode conter um bloco. O `</p>` do fim não achou parágrafo aberto, e a regra para um `</p>` sem nada para fechar é criar um vazio e fechá-lo na hora. Ninguém escreveria isso de propósito. Está na especificação porque as páginas faziam isso, e os navegadores precisavam concordar sobre o que mostrar.

## O caminho que não foi seguido

Por alguns anos pareceu que a web iria pelo outro lado. O XML, publicado em 1998, tem uma regra simples para erros: o primeiro para a leitura. O XHTML 1.0, de 2000, era o HTML reescrito como XML, e uma página servida como XHTML que esquece um `</li>` para no erro. O WebKit faz isso até hoje: mostra uma caixa com o erro e a página só até ele, sem o texto do item em que parou.

```figure strict-or-forgiving
A mesma lista lida pelas duas regras. O XML para no primeiro erro; o HTML tem uma resposta para cada um.
```

Os autores não queriam isso, e os leitores também não. O Internet Explorer, até a versão 8, nem mostrava uma página servida como XHTML, e por isso as páginas que se diziam XHTML eram escritas para funcionar também como HTML e servidas como HTML comum, e os navegadores as liam com o parser tolerante de qualquer jeito. Em 2004, Apple, Mozilla e Opera criaram o WHATWG para escrever o que os navegadores de fato faziam com o HTML, erros incluídos. O algoritmo de análise dele virou parte do HTML5, e o W3C parou o trabalho no XHTML 2 em 2009.

A ideia que venceu é que **toda sequência de caracteres é uma página.** A especificação não diz "isto é inválido, faça o que quiser". Para cada estado e cada caractere ela diz o que acontece depois, e para a maioria dos erros também dá nome a um erro de análise, que um validador aponta e um navegador ignora. Em `<p =a>`, o erro se chama `unexpected-equals-sign-before-attribute-name`, e o resultado é um `p` com um atributo de nome `=a`.

Ter uma resposta só para cada caso também é questão de segurança. Um site que aceita HTML nos comentários passa cada um por um filtro, que monta a árvore, tira dela o que é perigoso e a escreve de volta como texto. Se o filtro monta uma árvore e o navegador monta outra, um trecho que era só texto no filtro pode virar um `<script>` na página. Essa família de falhas se chama **mXSS**, e o jeito de evitá-la é o filtro ler a página com o mesmo algoritmo do navegador, caractere por caractere.

## Duas máquinas

O parser são duas máquinas, uma alimentando a outra. A primeira é o tokenizador, do capítulo anterior. A segunda é o **construtor da árvore**, e ela guarda duas coisas:

- **A pilha de elementos abertos.** Uma tag de início cria um elemento, acrescenta-o como filho do elemento do topo da pilha e o empilha. Uma tag de fim desempilha elementos até tirar o que tem o nome dela. O texto vai para o que estiver no topo.
- **O modo de inserção**, que diz onde o parser está na página: antes do `html`, no `head`, depois do `head`, no `body`, depois do `body`. O mesmo token quer dizer coisas diferentes em modos diferentes. Um `<title>` antes do body vai para o head; uma letra antes do body o abre.

O curso escreve sete modos, com os nomes que eles têm no código. O primeiro junta dois da especificação, o que espera o doctype e o que espera o `html`:

| Modo | Onde se está | O que ele cria, se faltar | O modo seguinte |
|---|---|---|---|
| `initial` | antes do `html` | `html` | `before-head` |
| `before-head` | antes do `head` | `head` | `in-head` |
| `in-head` | dentro do `head` | nada: o `head` se fecha | `after-head` |
| `after-head` | entre o `head` e o `body` | `body` | `in-body` |
| `in-body` | dentro do `body` | nada | `after-body`, no `</body>` |
| `after-body` | depois do `</body>` | nada | `after-after-body`, no `</html>` |
| `after-after-body` | depois do `</html>` | nada | nenhum |

Os dois últimos não são um beco: se ainda vier conteúdo depois do `</body>`, o parser volta para `in-body` e o põe lá.

Os elementos implícitos saem dos quatro primeiros. Uma página que começa com `Olá` está em `initial`, em que texto precisa de um `html`, e o parser cria um. O texto não é gasto nisso: o **mesmo token é tentado de novo** no modo seguinte, em que falta o `head`, e depois no outro, até cair num `body` que a página nunca escreveu.

```figure stack-and-mode
Cada token muda a pilha, e a pilha decide onde o próximo entra. Escolha uma página e avance: um token pode ser tentado de novo em vários modos antes de entrar.
```

A página da abertura é o segundo exemplo da figura. O `<p>` passa por quatro modos antes de entrar, e deixa `html`, `head` e `body` pelo caminho. O `"um"` vai para o topo da pilha, que é o `p`. O `<div>` está na lista dos que fecham um parágrafo: o `p` sai da pilha, e o `div` entra como filho do `body`. O `</div>` tira o `div`. O `</p>` procura um `p` na pilha, não acha nenhum, e a regra manda criar um vazio e fechá-lo na hora.

Duas coisas valem depois de cada token, em qualquer página. A pilha desce a árvore: cada elemento dela está dentro do que vem embaixo dele. E a árvore já é um documento, com o que chegou até ali. É a segunda que deixa o navegador mostrar metade de uma página enquanto o resto não vem. O custo também sai da figura: cada elemento entra na pilha uma vez e sai uma vez, e uma tag de fim perdida custa, no pior caso, uma olhada em cada elemento aberto. A máquina nunca volta a um token que já usou.

A alimentação corre também no outro sentido. Na especificação, é o construtor da árvore que, ao receber um `<style>` ou um `<title>`, manda o tokenizador entrar em texto bruto. O tokenizador do curso decide sozinho, pelo nome da tag. As duas formas só discordam onde o nome não basta: dentro de um `<svg>`, `title` e `style` são elementos comuns, com tags dentro, e só a árvore sabe que está num `<svg>`.

## As regras que fecham coisas

Quase toda a tolerância acontece quando um elemento começa ou termina:

- **Alguns elementos fecham um parágrafo.** Um `div`, uma lista, um título, o `hr` e os outros blocos fecham um `p` aberto antes de começar, e por isso `<p>a<div>` dá dois irmãos.
- **Um item novo fecha o antigo.** `<li>a<li>b` são dois itens. O `li` também fecha um `p` aberto, como os blocos do caso anterior. Um item de uma lista de fora continua aberto, porque a busca pelo item antigo para num `ul` ou num `ol`.
- **Elementos vazios nunca ficam abertos.** `br`, `img`, `hr`, `meta`, `link` e mais alguns entram e saem da pilha na hora. `<br/>` e `<br>` são a mesma coisa, e `</br>` é lido como `<br>`.
- **Uma tag de fim precisa de um elemento aberto.** `</span>` sem `span` aberto é ignorado. As exceções são o `</p>`, que cria um parágrafo vazio, e o `</br>`.

## Até onde uma tag de fim enxerga

Uma tag de fim procura o elemento dela na pilha, do topo para baixo, e tudo o que está acima dele sai junto. Falta dizer onde a busca **desiste**. Se ela sempre fosse até o fundo, um `</span>` perdido dentro de um cartão fecharia um `span` aberto muito antes, do lado de fora, e levaria junto o cartão inteiro.

Por isso há **barreiras**: elementos que a busca não atravessa. Para um `</li>`, a barreira é o `ul` ou o `ol` mais próximo, e um item de dentro nunca fecha o de fora. Para uma tag de fim como `</span>`, qualquer bloco é barreira. Para a de um bloco, só o `html` é: ela atravessa o que houver. A especificação diz que um elemento sem barreira no caminho está **no escopo**, e tem mais barreiras do que o curso, como as células de uma tabela e o `button`.

Compare o quarto e o quinto exemplo da figura:

- Em `<div><p><span>a</div>b`, o `</div>` é de um bloco. Ele passa pelo `span` e pelo `p`, acha o `div` e tira os três. O `b` fica fora de tudo.
- Em `<span>a<div>b</span>c`, o `</span>` olha o `div`, que é uma barreira, e desiste. Nada se fecha, e o `c` continua dentro do `div`, no mesmo nó de texto: `"bc"`.

## O que o curso deixa de fora

O construtor completo tem mais de vinte modos de inserção. Os que não estão na tabela servem a conteúdo que o curso não desenha:

- **Tabelas.** Texto dentro de uma `table` mas fora de uma célula é tirado dali e posto antes da tabela, uma regra chamada *foster parenting*.
- **Elementos de formatação.** `<p><b>x<p>y` deixa o `y` em negrito: `b`, `i`, `a` e os outros elementos de formatação ficam lembrados numa segunda lista e são reabertos depois que um bloco os fecha, e assim o segundo parágrafo ganha um `b` só dele. O algoritmo que resolve uma tag de fim fora de ordem é a "agência de adoção", uma das partes mais intrincadas do parser: para `<b><p>x</b>y` ele deixa um `b` vazio antes do parágrafo e outro em volta do `x` dentro dele, com o `y` fora dos dois.
- **Formulários, `template`, frames, e SVG e MathML**, que trazem regras e espaços de nomes próprios.
- **Scripts.** Um `<script>` pode chamar `document.write` e acrescentar caracteres à entrada enquanto ela é analisada.

Os testes do html5lib que conferem a sua árvore são filtrados pelos elementos que o curso conhece. Dentro desse conjunto, a sua árvore tem de bater com a que a suíte espera, linha por linha. Os exemplos deste capítulo também foram abertos no WebKit, que montou essas mesmas árvores.
