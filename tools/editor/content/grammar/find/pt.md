# Busca na linha
concept: f t F T, o ; e a , que os repetem, e o % para o par do parêntese
role: pular até um caractere

`fx` leva o cursor ao próximo `x` da linha, e `tx` até logo antes dele: o `t` para um caractere antes, e é isso que faz `dt)` apagar até um parêntese de fechar e deixar o parêntese. `F` e `T` fazem o mesmo para trás. A busca nunca sai da linha, e uma contagem acha tantos: `2f,` vai para a segunda vírgula. Se não há achados suficientes, o movimento falha e o cursor não anda. As buscas para a frente são inclusivas, então `df,` leva a vírgula; as para trás são exclusivas, então `dF,` deixa o caractere sob o cursor.

`;` repete a última das quatro buscas e `,` a repete na direção contrária. O editor guarda a última para você e a passa em `m.last`, como `{ key, ch }`, então `,` depois de `fx` funciona como `Fx`. Um detalhe: `;` depois de `tx`, com o cursor logo antes de um `x`, acharia o mesmo `x` e não andaria, então um `t` ou `T` repetido pula um achado colado no cursor. Com contagem de 2 ou mais, como em `2;`, nada é pulado: a busca anda de qualquer jeito.

`%` acha o primeiro parêntese, um de `()[]{}`, a partir do cursor, na linha, e pula para o par dele, contando o aninhamento: em `f(a, (b))`, `%` no primeiro `(` vai para o último `)`. É inclusivo, então `d%` leva os dois parênteses e o que há entre eles. Ele atravessa linhas, e é assim que pula do `{` que abre um bloco para o `}` que o fecha. Com contagem, o `%` quer dizer outra coisa: `50%` vai para a linha do meio do arquivo.

Escreva `findMotion(doc, pos, m)`: `m.key` é `f`, `t`, `F`, `T`, `;`, `,` ou `%`, e `m.arg` é o caractere procurado. Como na peça 6, `want` é a coluna em que o movimento para.

O que vem pronto para esta peça:

- `doc.line(row)`, `doc.lineCount()`, `doc.lineLength(row)` e `doc.firstNonBlank(row)`, como na peça 6.
- `new Walker(doc, pos)`, o da peça 9, para o `%` atravessar linhas.
- `Pos`, `Motion` e `MotionContext` são os da peça 6.

## Hints
- Transforme `;` e `,` numa busca comum primeiro: `;` usa `m.last.key`, `,` a tecla oposta (`f`↔`F`, `t`↔`T`), as duas com `m.last.ch`. Sem `m.last`, não há o que repetir.
- Procure uma coluna por vez a partir de `pos.col`, sem nunca testar a coluna do próprio cursor. Para `t` e `T`, volte uma coluna na direção do cursor no fim.
- Para o pulo depois do `t`: ao repetir `t` ou `T` com contagem 1 ou nenhuma, ignore o primeiro achado se ele for o caractere logo ao lado.
- Para o `%`, um `Walker` atravessa linhas: ande com `inc()` a partir de um parêntese de abrir (ou `dec()` de um de fechar), somando 1 a cada parêntese igual ao do começo e subtraindo 1 a cada par, até chegar ao par na profundidade 0.
- `N%` vai para a linha `ceil(N × linhas / 100)`, contando de 1, no primeiro não branco, e é por linha. Acima de 100 falha.

## Reading: Pulos curtos
`f` e `t` são os movimentos mais precisos que o Vim tem: duas teclas até qualquer caractere da linha que você está vendo. Junto com um operador eles viram as edições de todo dia, `ct(` para mudar o nome de uma função, `dt,` para apagar um argumento, `yf;` para copiar até o fim de uma instrução.

O `%` é mais velho que o Vim; o Vi já o tinha para parênteses, colchetes e chaves. A versão do Vim também pula entre `#if` e `#endif` e, com um plugin que vem com o Vim, entre `if` e `end` em muitas linguagens. O curso fica com os três pares de parênteses, e conta todo parêntese que encontra. O Vim tem mais cuidado: não conta um que esteja entre aspas duplas, então em `f(")", x)` o `%` dele chega ao último `)` e o seu para no primeiro, e não forma par de um `\)` escapado com um `(` comum.

Nenhuma destas buscas é a busca `/` do Vim, que procura um padrão em qualquer lugar do arquivo; essa fica fora do curso, e o último capítulo diz o que ela pediria.

## Rules
- `f t F T` procuram só na linha atual, e uma contagem acha tantos achados.
- `f` e `t` são inclusivos; `F` e `T` são exclusivos.
- `t` para um antes do achado, `T` um depois.
- `;` repete a última busca, `,` a repete ao contrário; um `t` repetido pula o achado colado.
- `%` pula para o par do primeiro parêntese a partir do cursor, contando o aninhamento, e é inclusivo; `N%` vai para uma porcentagem do arquivo, por linha.
