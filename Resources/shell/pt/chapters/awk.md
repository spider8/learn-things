## Padrão e ação

O `awk` lê a entrada uma linha de cada vez, como o `grep` e o `sed`, mas já quebra cada linha em campos. Um programa `awk` é uma lista de regras na forma `padrão { ação }`: para cada linha, cada regra cujo padrão casa roda a sua ação. Sem padrão, a ação roda em toda linha. Sem ação, a linha que casou é impressa inteira.

O programa vai entre aspas simples, sempre. Dentro dele, `$1` é o primeiro campo da linha, e não um argumento do shell:

```bash
awk '{ print $1 }' notas.txt
awk '/ERROR/' app.log
awk '/ERROR/ { print $2, $4 }' app.log
```

A primeira linha imprime só os nomes. A segunda é um `grep`: padrão sem ação. A terceira junta os dois e imprime a hora e o usuário das linhas de erro. A vírgula no `print` separa os valores com um espaço na saída.

## Campos: $1, $NF, NF e NR

Sem outra instrução, o `awk` separa os campos por espaços e tabs, quantos houver, e ignora os do começo da linha. Isso resolve o problema do `cut` com espaços repetidos, do guia de colunas.

`NF` é o número de campos da linha, e `$NF` é o último campo. `NR` é o número da linha (*number of records*). `$(NF-1)` é o penúltimo:

```bash
awk '{ print NR, $1, $NF }' notas.txt
awk '{ print $(NF-1), $NF }' access.log | head -3
```

`NF` também mede as linhas. Aqui, quantas palavras tem cada verso do poema e quantos versos têm cada tamanho; as linhas vazias têm 0 campos:

```bash
awk '{ print NF }' poema.txt | sort -n | uniq -c
```

## Outros separadores: -F e OFS

`-F` muda o separador de entrada, que também se chama `FS`. Para o CSV, é a vírgula; para o arquivo de usuários, os dois-pontos. `OFS` é o separador de saída, o que a vírgula do `print` põe entre os valores, e se passa com `-v`:

```bash
awk -F, '{ print $2, $3 }' vendas.csv | head -3
awk -F: -v OFS=' -> ' '{ print $1, $NF }' usuarios.txt | head -3
```

Um detalhe pega todo mundo: `print` sozinho imprime a linha como ela chegou, sem usar o `OFS`. O `awk` só remonta a linha com o separador novo quando algum campo muda. O truque é `$1 = $1`, que não muda nada mas obriga a remontar:

```bash
awk -F, -v OFS=';' '{ print }' vendas.csv | head -2
awk -F, -v OFS=';' '{ $1 = $1; print }' vendas.csv | head -2
```

Há mais duas regras escondidas aí. Ler um campo que não existe dá um texto vazio, sem erro e sem mudar o `NF`. Escrever num campo além do último cria os que faltam no meio, vazios, e o `NF` cresce:

```figure awk-fields
A linha e os seus campos. O $0 só é remontado com o OFS quando algum campo muda. Mude o número do campo, e leia ou escreva nele.
```

## print e printf

`print` é para o dia a dia. `printf` é o mesmo `printf` do shell, com o modelo primeiro e os valores depois, separados por vírgula. Ele não põe a quebra de linha sozinho: o `\n` vai no modelo. Com ele, a média de cada aluno sai com uma casa decimal e alinhada:

```bash
awk '{ printf "%-6s %5.1f\n", $1, ($2 + $3 + $4) / 3 }' notas.txt
```

`%-6s` é um texto com 6 posições, alinhado à esquerda; `%5.1f`, um número com 5 posições e uma casa depois do ponto. As contas no `awk` já são com decimais, sem a limitação do `$(( ))` do shell.

Há uma armadilha fora do app, que roda os scripts com a localidade do inglês: num Terminal em português, o `awk` do macOS espera vírgula nas casas. Ele lê `18.90` como 18 e segue em frente, sem erro, com a conta errada. `LC_ALL=C awk ...` faz o ponto valer.

## Filtrar linhas: regex e condições

O padrão pode ser uma regex, como no `grep`, ou qualquer condição: comparações com `==`, `!=`, `<`, `>=`, combinadas com `&&`, `||` e `!`. `~` testa se um campo casa com uma regex, e `!~`, se não casa. A regex do `awk` é a estendida, a do `grep -E`; no `awk` do macOS, intervalos como `{3}` funcionam, mas `awk`s mais antigos, como o mawk de algumas distribuições Linux, os tratavam como texto:

```bash
awk -F, '$2 == "Sul"' vendas.csv
awk '$9 >= 400 { print $9, $7 }' access.log | sort | uniq -c
awk -F: '$NF ~ /bash$/ { print $1 }' usuarios.txt
```

O cabeçalho do CSV cria uma armadilha. O `awk` só compara como número quando os dois lados são números; se um deles for texto, compara letra a letra. Um campo é número se parecer um, e `quantidade` não parece, então `"quantidade" >= "40"` é verdade porque `q` vem depois de `4`. O cabeçalho aparece no meio das vendas grandes. `NR > 1` pula a primeira linha:

```bash
awk -F, '$4 >= 40' vendas.csv
echo "=========="
awk -F, 'NR > 1 && $4 >= 40' vendas.csv
```

A regra do "parece número" vale para o que veio da entrada: os campos, as partes de um `split`, o valor de um `-v`. Um texto escrito entre aspas no programa é sempre texto, e o que sai de `substr` também, mesmo que só tenha dígitos. Letra a letra, `10` vem antes de `9`, porque `1` vem antes de `9`. Some 0 para transformar um texto em número:

```bash
printf '10\n9\n' | awk '$1 > "5"'
echo "=========="
printf 't=10\nt=9\n' | awk '{ t = substr($1, 3) } t > max { max = t } END { print max }'
printf 't=10\nt=9\n' | awk '{ t = substr($1, 3) + 0 } t > max { max = t } END { print max }'
```

O primeiro comando perde o 10, e o segundo diz que o maior dos dois é o 9. Só o último acerta.

## BEGIN e END: somas, médias e máximos

`BEGIN` é um padrão que casa antes da primeira linha, e `END`, depois da última. No meio, as regras acumulam; no `END`, o resultado sai. Variáveis do `awk` não precisam ser criadas: começam vazias, e numa conta valem 0.

O total vendido é a soma de quantidade vezes preço, sem o cabeçalho. A média das primeiras notas divide a soma por `NR`, que no `END` vale o número de linhas lidas:

```bash
awk -F, 'NR > 1 { total += $4 * $5 } END { printf "%.2f\n", total }' vendas.csv
awk '{ soma += $2 } END { print soma / NR }' notas.txt
```

O máximo guarda o maior valor visto até agora e a linha onde ele estava:

```bash
awk -F, 'NR > 1 && $4 > max { max = $4; linha = $0 } END { print linha }' vendas.csv
```

Como `max` começa vazio, que vale 0, isso só funciona com valores positivos. Para aceitar negativos, comece pelo primeiro valor: `NR == 2 || $4 > max`.

## Contar e somar por grupo: arrays

Um array do `awk` é indexado por texto: `total["Sul"]`. Isso faz dele um contador por grupo. Cada linha soma no grupo da sua região, e no `END` um `for (r in total)` passa por todas as chaves:

```bash
awk -F, 'NR > 1 { total[$2] += $4 * $5 } END { for (r in total) printf "%s %.2f\n", r, total[r] }' vendas.csv | sort
```

A linha entra, soma no grupo dela e é esquecida. O que fica na memória é um valor por chave, e não o arquivo: um log de 10 milhões de linhas com 200 IPs diferentes ocupa 200 posições. É a diferença para o `sort | uniq -c`, que precisa ordenar todas as linhas antes de contar a primeira.

```figure awk-accumulate
Cada linha cai no balde da sua região. No END só restam os baldes, em ordem nenhuma: por isso o sort vem depois.
```

O `for ... in` não garante ordem nenhuma. Veja nas **Etapas**: antes do `sort`, as regiões saem embaralhadas. Por isso o resultado quase sempre passa por um `sort` no fim. A mesma receita dá os bytes enviados para cada IP, do maior para o menor:

```bash
awk '{ bytes[$1] += $NF } END { for (ip in bytes) print bytes[ip], ip }' access.log | sort -rn
```

Contar é somar 1: `n[$3]++` conta as vendas de cada produto. `length(n)` diz quantas chaves o array tem; o `awk` do macOS e o gawk aceitam, mas `awk`s mais antigos não. `if (chave in n)` testa se uma chave existe sem criá-la.

Um relatório completo junta tudo: o cabeçalho, as linhas ordenadas e o total geral. O `print ... | "comando"` manda a saída do `awk` para outro programa, e o `close` espera ele terminar antes de imprimir a última linha:

```bash
awk -F, '
NR > 1 { total[$2] += $4 * $5; geral += $4 * $5 }
END {
  printf "%-14s %10s\n", "regiao", "total"
  ordem = "sort -k2,2nr"
  for (r in total) printf "%-14s %10.2f\n", r, total[r] | ordem
  close(ordem)
  printf "%-14s %10.2f\n", "geral", geral
}' vendas.csv
```

## Variáveis do shell: -v

O programa está entre aspas simples, então o shell não troca `$regiao` pelo valor: o `awk` recebe `$regiao` do jeito que foi escrito. No exemplo, entre as aspas duplas do `awk`, ele é só um texto, e nenhuma região se chama `$regiao`. Nada dá erro; só não sai nada. O jeito certo é `-v nome=valor`, que cria uma variável do `awk` antes de ele começar. Só as barras invertidas mudam no caminho: `-v` lê `\t` como um tab, e `\\` como uma barra só:

```bash
regiao=Sul
awk -F, '$2 == "$regiao" { print $3, $4 }' vendas.csv
echo "=========="
awk -F, -v r="$regiao" '$2 == r { print $3, $4 }' vendas.csv
```

Abrir as aspas no meio para o shell expandir (`'$2 == "'"$regiao"'"'`) funciona, mas quebra com aspas no valor e é difícil de ler.

## Funções de texto

`length(s)` dá o tamanho, `substr(s, início, n)` corta um pedaço (contando do 1), `tolower` e `toupper` trocam a caixa, e `index(s, t)` diz onde `t` começa dentro de `s` (0 se não estiver). Na segunda linha, o `index` serve de padrão, porque 0 é falso, e sai a primeira palavra do campo 4, o nome completo, quando ele tem mais de uma:

```bash
awk '{ print toupper(substr($1, 1, 1)) substr($1, 2), length($1) }' notas.txt
awk -F: 'index($4, " ") { print substr($4, 1, index($4, " ") - 1) }' usuarios.txt | head -4
```

`split(s, partes, sep)` quebra um texto num array e devolve quantas partes deu. `sub(regex, troca, alvo)` troca a primeira ocorrência, como o `s` do `sed`, e `gsub` troca todas; sem o alvo, mexem em `$0`. Aqui, a hora e o minuto de cada acesso, tirados da data, e os pontos de um texto trocados por barras:

```bash
awk '{ split($4, t, ":"); print t[2] ":" t[3] }' access.log | sort | uniq -c | head -3
echo 'a.b.c' | awk '{ n = gsub(/\./, "/"); print n, $0 }'
```

`match(s, regex)` procura a regex e guarda onde ela começa em `RSTART` e o tamanho em `RLENGTH`. Com o `substr`, extrai só o número de `took=120ms`, e o `sort` acha os três pedidos mais lentos:

```bash
awk 'match($0, /took=[0-9]+/) { print substr($0, RSTART + 5, RLENGTH - 5) }' app.log | sort -n | tail -3
```

O `awk` do macOS (a versão 20200816) conta bytes, e não letras: `length` de uma palavra com acento sai maior, e `substr` pode cortar uma letra no meio. O gawk, o awk do GNU, conta letras e tem funções a mais, como `gensub` e `strftime`, que aqui dão `calling undefined function`. Existe também o `getline`, que lê uma linha a mais por conta própria; raramente faz falta.

```bash
echo 'ação' | awk '{ print length($0) }'
```

## Cola

```cola
awk '{ print $1 }' arq            primeiro campo de cada linha
awk '/re/' arq                    linhas que casam (como o grep)
padrão { ação }                   a ação roda nas linhas que casam
$1 .. $NF  $0                     campos, último campo, a linha toda
NF  NR                            nº de campos, nº da linha
-F,  -F:                          separador de entrada (FS)
-v OFS=';'  $1 = $1               separador de saída e remontar a linha
print a, b                        valores separados pelo OFS
printf "%-6s %5.1f\n", a, b       saída formatada, sem \n automático
$3 > 10  $2 == "Sul"  $1 ~ /re/   condições como padrão
NR > 1                            pula o cabeçalho
substr($1, 3) + 0                 transforma um texto em número
BEGIN { }  END { }                antes da primeira e depois da última linha
soma += $4                        variáveis começam vazias (0)
n[$2]++  t[$2] += $4              contar e somar por grupo
for (k in t) ... | sort           a ordem do for não é garantida
-v nome="$var"                    passa uma variável do shell
length  substr  index  tolower    funções de texto
split  sub  gsub  match           quebrar, trocar, procurar
```
