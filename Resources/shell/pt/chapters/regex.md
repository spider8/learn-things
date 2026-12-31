## Padrão, não texto

Uma expressão regular, ou regex, descreve um conjunto de textos em vez de um texto só. O `grep`, o `sed` e o `awk` usam todas, e quase tudo o que vale para uma vale para as outras. Neste guia os exemplos usam o `grep -o`, que mostra exatamente o pedaço que casou.

A maioria dos caracteres casa com ele mesmo. Alguns são especiais. O ponto `.` casa com qualquer caractere, um só. O asterisco `*` repete o que vem antes dele zero ou mais vezes, então `.*` é "qualquer coisa, inclusive nada". Aqui, os `checkout` que levaram entre 400 e 499 milissegundos:

```bash
grep 'checkout took=4..ms' app.log
```

`^` prende o padrão ao começo da linha, e `$` ao fim. Sem eles, o padrão casa em qualquer lugar. Com os dois, ele precisa ocupar a linha inteira:

```bash
grep '^#' server.conf
grep '00$' server.conf
grep -c '^$' server.conf
```

Escreva a regex sempre entre aspas simples. Dentro delas o shell não toca em nada; sem elas, o `*` vira glob, o `$` vira variável e a barra invertida some antes de chegar ao `grep`.

O asterisco já apareceu neste curso com outro sentido, nos globs do capítulo de expansões, e a confusão é comum porque são duas linguagens com os mesmos sinais. No glob, `*` é um texto qualquer por conta própria. Na regex, ele repete o que vem antes, e sozinho não quer dizer nada. O glob também cobre sempre o nome inteiro, enquanto a regex se contenta com um trecho:

| No glob | Na regex | Quer dizer |
| --- | --- | --- |
| `*` | `.*` | qualquer texto, inclusive nenhum |
| `?` | `.` | um caractere qualquer |
| `.` | `\.` | um ponto |
| `[!a]` | `[^a]` | um caractere que não seja `a` |
| `*.txt` | `^.*\.txt$` | o nome inteiro, de ponta a ponta |

```figure glob-or-regex
O mesmo padrão lido como glob e como expressão regular. O asterisco não quer dizer a mesma coisa.
```

É por isso que `find -name '*.txt'` e `grep '\.txt$'` acham os mesmos nomes com padrões tão diferentes: o `find` usa glob, o `grep` usa regex.

## Classes de caracteres

Colchetes casam com **um** caractere da lista: `[aeiou]` é uma vogal, `[0-9]` um dígito, `[a-z]` uma letra minúscula. Um `^` logo depois do `[` inverte a lista: `[^0-9]` é qualquer coisa que não seja dígito. Aqui, os códigos de status 4xx e 5xx, contados por código:

```bash
grep ' [45][0-9][0-9] ' access.log | cut -d' ' -f9 | sort | uniq -c
```

Faixas como `a-z` seguem a ordem dos caracteres e deixam de fora as letras com acento. As classes POSIX, escritas com colchete e dois-pontos **dentro** de outro colchete, respeitam o idioma: `[[:alpha:]]` (letra), `[[:digit:]]` (dígito), `[[:alnum:]]` (letra ou dígito), `[[:upper:]]`, `[[:lower:]]`, `[[:space:]]` (espaço, tab) e `[[:punct:]]` (pontuação):

```bash
echo 'café, açaí e pão' | grep -o '[a-z][a-z]*'
echo 'café, açaí e pão' | grep -o '[[:alpha:]][[:alpha:]]*'
```

Atalhos como `\d` (dígito) e `\w` (letra, dígito ou `_`) vêm de outras linguagens e não fazem parte do POSIX. O `grep` do macOS aceita os dois, o `grep` do Linux não aceita `\d` sem `-P`, e o `sed` do macOS lê `\d` como a letra `d`, sem aviso:

```bash
echo 'pedido 42' | grep -o '\d\d'
echo 'pedido 42' | sed 's/\d/N/'
echo 'pedido 42' | sed 's/[0-9]/N/'
```

O `sed` trocou o `d` de `pedido`. Em script, use `[0-9]` e as classes POSIX, que funcionam em todo lugar.

## Básica e estendida

Existem duas gramáticas de regex. A **básica** (BRE) é a padrão do `grep` e do `sed`. A **estendida** (ERE) vem com `grep -E`, `sed -E` e é a única do `awk`. A diferença é quais caracteres são especiais sem barra: na estendida, `+`, `?`, `|`, `( )` e `{ }` são operadores; na básica, eles são texto comum:

```bash
echo 'aaa a+ b' | grep -o 'a+'
echo 'aaa a+ b' | grep -oE 'a+'
```

Na estendida, `+` é "uma ou mais vezes", `?` é "zero ou uma vez" e `{n,m}` é "de n a m vezes" (`{4}` exatamente 4, `{4,}` 4 ou mais). Os `took=` de quatro dígitos são as ações que passaram de um segundo:

```bash
grep -oE 'took=[0-9]{4,}ms' app.log | cut -d= -f2 | sort -n
```

O `?` torna o anterior opcional. A grafia americana e a britânica de uma palavra cabem num padrão só:

```bash
echo 'color, colour, colouur' | grep -oE 'colou?r'
```

A básica tem as mesmas repetições com barra, `\{4,\}` no lugar de `{4,}`:

```bash
grep -o 'took=[0-9]\{4,\}ms' app.log
```

O `\+` e o `\?` também funcionam na básica do `grep` do macOS e do GNU, mas são extensões. Na dúvida, use `-E`: o padrão fica mais limpo e se comporta igual no `grep`, no `sed -E` e no `awk`.

## Grupos e alternativas

Na estendida, `|` separa alternativas: `login|logout` casa com uma ou com a outra. Parênteses delimitam até onde a alternativa vai, e sem eles `action=login|logout` seria `action=login` ou `logout` sozinho:

```bash
grep -E 'action=(login|logout)' app.log | grep -o 'user=[a-z]*' | sort | uniq -c
```

Um grupo também pode ser repetido como um bloco. Um IPv4 são três vezes "dígitos e ponto" e depois mais dígitos:

```bash
grep -oE '^([0-9]{1,3}\.){3}[0-9]{1,3}' access.log | sort -u
```

```figure regex-anatomy
Cada peça da expressão e o pedaço do IP que ela pegou, volta por volta do grupo.
```

Essa expressão confere a **forma**, e não o valor: `999.1.1.1` também casa. Uma regex compara caracteres, não números, e "de 0 a 255" escrito com caracteres fica ilegível. Use a regex para achar os candidatos e confira o valor com conta, no `awk` ou no shell.

## Retrovisores

Na básica, o texto que casou com cada grupo `\( \)` fica guardado, e `\1` repete esse mesmo texto mais adiante no padrão. É o jeito de achar uma palavra repetida:

```bash
printf 'para para o carro\ncasa amarela\num texto normal\n' > sentences.txt
grep -n '\([[:alpha:]][[:alpha:]]*\) \1' sentences.txt
```

A segunda linha casou sem ter palavra repetida: o grupo pegou o `a` do fim de `casa`, e o `\1` achou o `a` do começo de `amarela`. Falta exigir que o grupo comece e termine numa borda de palavra. No `grep`, `\<` marca o começo de uma palavra e `\>` o fim:

```bash
#| printf 'para para o carro\ncasa amarela\num texto normal\n' > sentences.txt
grep -n '\<\([[:alpha:]][[:alpha:]]*\) \1\>' sentences.txt
```

O retrovisor tem um preço. Sem ele, o `grep` percorre a linha uma vez, acompanhando todas as possibilidades ao mesmo tempo. Com ele, precisa supor um tamanho para o grupo, comparar, voltar e supor outro. Numa linha com 2.000 letras `a`, `grep '\(a*\)\1b'` levou 0,05 segundo no Mac em que este curso foi escrito; com 20.000, levou 11. O mesmo padrão sem o `\1` levou menos de um centésimo nas duas.

Os retrovisores são da básica. O `grep -E` do macOS e o do GNU também aceitam `\1`, mas o POSIX não garante, e no `sed` o lugar natural deles é na troca, como você vai ver no guia de sed. As bordas também variam: o `grep` dos dois sistemas entende `\<`, `\>` e `\b`, mas o `sed` do macOS só entende `[[:<:]]` e `[[:>:]]`. Quando a palavra é o padrão inteiro, o `-w` do `grep` resolve sem nada disso.

## Gulosa por natureza

Um padrão quase sempre pode casar em mais de um lugar e com mais de um tamanho, e duas regras decidem o trecho que sai. A primeira: ganha o casamento que **começa mais à esquerda**. A busca tenta na primeira posição da linha, e só anda para a direita se nada casar ali. A segunda: entre os que começam no mesmo lugar, ganha **o mais longo**. O POSIX manda assim até nas alternativas:

```bash
echo abcd | grep -oE 'a|ab|abc'
```

Sai `abc`, embora o `a` tenha sido escrito primeiro. Em Python e em JavaScript sairia `a`: lá vale a primeira alternativa que servir. Uma expressão copiada de uma linguagem para a outra pode mudar de resultado sem dar erro.

Por causa da segunda regra, uma repetição pega o máximo que conseguir. `user=.* ` quer dizer "de `user=` até o **último** espaço da linha que ainda deixe o padrão casar", e não até o primeiro:

```bash
grep -o 'user=.* ' app.log | head -3
```

O jeito de parar no primeiro espaço é não deixar o `.` engolir espaços: `[^ ]*`, "qualquer coisa menos espaço". A mesma ideia serve para aspas (`"[^"]*"`), tags (`<[^>]*>`) e campos de CSV (`[^,]*`):

```bash
echo '<b>um</b> e <b>dois</b>' | grep -o '<b>.*</b>'
echo '<b>um</b> e <b>dois</b>' | grep -o '<b>[^<]*</b>'
grep -o 'user=[^ ]*' app.log | head -3
```

Dá para calcular o resultado à mão com uma ideia só: cada repetição pega tudo o que consegue e **devolve** um caractere por vez, até o resto do padrão caber. O `.*` vai até o fim da linha e volta quatro casas para o `</b>` caber. O `[^<]*` nem chega ao segundo par, porque para no primeiro `<`. Os programas usam caminhos mais rápidos, mas chegam ao mesmo trecho:

```figure greedy-walk
A busca passo a passo: o .* vai até o fim da linha e volta só o necessário, e o [^<]* não consegue passar do primeiro <. Troque o padrão e a linha.
```

A mesma regra explica o tropeço mais estranho do `*`. Zero vezes também vale, então `n*` casa com o **texto vazio**, e há um texto vazio em cada posição da linha. Em `banana`, a busca começa no `b`, onde não há `n` nenhum, e o casamento mais à esquerda já é esse vazio: o `sed`, que troca o trecho casado, põe o hífen na frente e deixa os `n` quietos. Para exigir pelo menos um, repita a letra, `nn*`, ou use o `+` da estendida:

```bash
echo banana | sed 's/n*/-/'
echo banana | sed 's/nn*/-/'
echo banana | sed -E 's/n+/-/'
```

Algumas linguagens têm repetições preguiçosas, como `.*?`. Nem a básica nem a estendida têm. O `grep` do macOS até aceita `.*?`, mas o `sed` da mesma máquina recusa com `repetition-operator operand invalid`; o `[^x]*` é o que funciona no `grep`, no `sed` e no `awk`, em qualquer sistema.

## Escapar o que é especial

Para procurar um caractere especial como ele mesmo, ponha uma barra invertida antes: `\.` é um ponto, `\*` um asterisco, `\$` um cifrão. Outra saída é colocá-lo sozinho entre colchetes, onde quase tudo perde o poder: `[.]`, `[*]`, `[$]`. Os nomes de arquivo pedidos no log, com o ponto da extensão de verdade:

```bash
grep -oE '/[a-z-]+\.(html|css|png|jpg|ico)' access.log | sort | uniq -c | sort -rn
```

Quando a regex precisa de uma variável do shell, use aspas duplas, e aí o `$` e a barra da regex precisam de cuidado, porque o shell olha para eles antes. Um `$` seguido de letra vira variável; no fim do padrão, ou antes de algo que não é nome, ele passa:

```bash
level=WARN
grep -c "^2026-12-12 08:[0-9:]* $level" app.log
grep -c "took=[0-9]*ms\$" app.log
```

Se o que vem do usuário deve ser procurado como texto, não como regex, a resposta é o `grep -F` do guia de grep.

## Cola

```cola
.                                       um caractere qualquer
*                                       o anterior, zero ou mais vezes
^  $                                    começo e fim da linha
[abc]  [a-z]                            um caractere da lista ou da faixa
[^abc]                                  um caractere fora da lista
[[:alpha:]]                             letra, inclusive com acento
[[:digit:]]                             dígito (o mesmo que [0-9])
[[:alnum:]]                             letra ou dígito
[[:space:]]                             espaço, tab e afins
[[:upper:]]  [[:lower:]]  [[:punct:]]   maiúscula, minúscula, pontuação
grep -E  sed -E                         regex estendida
+  ?                                    (estendida) uma ou mais / zero ou uma vez
{n}  {n,}  {n,m}                        (estendida) n vezes / n ou mais / de n a m
\{n,m\}                                 o mesmo, na básica
a|b                                     (estendida) a ou b
( )                                     (estendida) grupo; \( \) na básica
\1                                      o texto que o grupo 1 casou
\<  \>                                  começo e fim de palavra no grep
[[:<:]]  [[:>:]]                        começo e fim de palavra no sed do macOS
[^x]*                                   até o próximo x, sem ser guloso
\.  [.]                                 um ponto de verdade
```
