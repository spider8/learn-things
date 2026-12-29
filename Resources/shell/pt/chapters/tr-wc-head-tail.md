## tr: trocar caracteres

O `tr` troca caracteres, um por um: o primeiro da primeira lista vira o primeiro da segunda, o segundo vira o segundo, e assim por diante. Ele não sabe o que é uma palavra nem uma linha, só caracteres:

```bash
head -2 poema.txt | tr 'aeiou' 'AEIOU'
```

Por isso ele não serve para trocar uma palavra por outra. Pedir `tr casa lar` parece trocar `casa` por `lar`, e o que sai é outra coisa. Quem troca palavras é o `sed`, que tem o guia dele:

```bash
echo casa | tr casa lar
echo casa | sed 's/casa/lar/'
```

O `c` virou `l` e o `s` virou `r`, cada um pela sua posição. O `a` está duas vezes na primeira lista, e vale a última: a quarta posição. A segunda lista só tem três letras, e nesse caso o `tr` repete a última dela, o `r`, até as duas ficarem do mesmo tamanho.

```figure tr-map
O tr troca letra por letra, pela posição nas duas listas. Se a segunda acaba antes, a última letra se repete. Mude o comando, ou o que entra.
```

Um uso de todo dia é trocar um separador por quebras de linha, para cada item ficar numa linha. O `PATH`, por exemplo, é uma lista separada por `:`:

```bash
echo "$PATH" | tr ':' '\n'
```

Diferente de quase todos os comandos dos outros guias, o `tr` não aceita o nome de um arquivo: ele lê **só** a entrada padrão. Com um nome a mais, ele reclama e mostra como se usa. Mande o arquivo com `<`, como no capítulo de redirecionamento:

```bash,falha,erro:usage
tr '[:lower:]' '[:upper:]' < notas.txt | head -2
tr '[:lower:]' '[:upper:]' notas.txt
```

## Classes, acentos e o idioma

Além de faixas como `a-z`, o `tr` entende as classes POSIX do guia de expressões regulares: `'[:lower:]' '[:upper:]'` troca minúsculas por maiúsculas. No macOS, com o idioma em UTF-8, as classes incluem as letras com acento, e dá até para trocar uma letra acentuada por outra:

```bash
echo 'Não, Sabiá, ação' | tr '[:lower:]' '[:upper:]'
echo 'Não, Sabiá, ação' | tr 'ãáç' 'aac'
```

O `tr` do GNU, no Linux, trabalha com bytes. Lá, o `[:upper:]` não alcança o `á`, e uma letra acentuada numa lista vira dois bytes soltos, com resultados estranhos. Num script que precisa rodar nos dois sistemas, não conte com o `tr` para mexer em acentos.

## Apagar e espremer: -d e -s

`-d` apaga os caracteres da lista. Sem a pontuação, o poema fica só com letras e espaços:

```bash
head -4 poema.txt | tr -d '[:punct:]'
```

O caso mais útil do `-d` é o arquivo que veio do Windows, onde cada linha termina com `\r\n` em vez de só `\n`. O `\r` sobrando quebra comparações e aparece como `^M` no `cat -v`:

```bash
printf 'ana\r\nbruno\r\n' > windows.txt
cat -v windows.txt
tr -d '\r' < windows.txt | cat -v
```

`-s` espreme repetições: cada sequência de um caractere da lista vira um só. `tr -s ' '` junta espaços, como no guia de colunas, e `tr -s '\n'` junta quebras de linha, o que some com as linhas vazias:

```bash
tr -s '\n' < poema.txt | head -6
```

## O complemento: uma palavra por linha

`-c` usa o complemento da primeira lista: tudo o que **não** está nela. Com `-cs '[:alpha:]' '\n'`, cada sequência de caracteres que não são letras vira uma quebra de linha só, e o texto sai com uma palavra por linha:

```bash
head -2 poema.txt | tr -cs '[:alpha:]' '\n'
```

O apóstrofo também não é letra, então `qu'inda` vira duas palavras. Para mantê-lo, ponha-o na lista: `"[:alpha:]'"`.

## wc: contar

O `wc` conta linhas, palavras e bytes, nessa ordem. `-l`, `-w` e `-c` escolhem o que mostrar, e `-m` conta caracteres em vez de bytes, o que faz diferença com acentos:

```bash
wc poema.txt
wc -l -w poema.txt
wc -c poema.txt
wc -m poema.txt
```

O `-l` conta quebras de linha, não linhas. Se a última linha de um arquivo não termina com `\n`, ela não entra na conta.

O `wc` do macOS alinha os números à direita, com espaços na frente, mesmo quando o arquivo vem pelo `<` e o nome some. Numa variável, os espaços vão junto. Uma conta com `$(( ))` devolve só o número, e o `grep -c` do guia de grep conta linhas sem espaço nenhum:

```bash
n=$(wc -l < poema.txt)
echo "[$n]"
echo "[$((n))]"
```

## head: o começo

O `head` imprime as primeiras linhas, 10 se você não disser quantas. `-n 3` são três; a forma curta `head -3` também funciona. `-c` conta bytes em vez de linhas:

```bash
head -n 3 app.log
head -c 20 poema.txt
echo
```

O `head` do GNU aceita um número negativo, `head -n -2`, para "tudo menos as duas últimas". O do macOS não aceita e reclama de `illegal line count`.

## tail: o fim, e pular o começo

O `tail` imprime as últimas linhas. Com um `+` na frente do número, o sentido muda: `tail -n +2` é "da linha 2 até o fim", o jeito padrão de pular o cabeçalho de um CSV:

```bash
tail -n 3 app.log
echo "----------"
tail -n +2 vendas.csv | head -3
```

Num servidor, você vai ver muito `tail -f app.log`: ele imprime o fim do arquivo e fica esperando linhas novas, até você apertar Control-C. Aqui no app, que roda cada exemplo e espera ele terminar, isso não funciona.

## Linhas do meio

Para pegar as linhas de 5 a 7, combine os dois: `head -n 7` fica com as sete primeiras, e o `tail -n 3` com as três últimas delas. Ou comece pela linha 5 com `tail -n +5` e fique com três. Enquanto a faixa couber no arquivo, as duas formas dão o mesmo resultado:

```bash
head -n 7 app.log | tail -n 3
echo "----------"
tail -n +5 app.log | head -n 3
```

Quando o fim da faixa passa da última linha, elas se separam. O `app.log` tem 23 linhas. Pedindo da 5 à 25, o `head -n 25` deixa passar o arquivo inteiro, e o `tail -n 21` conta 21 linhas a partir do fim: a primeira que sai é a 3, e não a 5. Nenhuma das duas formas reclama:

```bash
echo "$(head -n 25 app.log | tail -n 21 | wc -l) linhas com o head antes"
echo "$(tail -n +5 app.log | head -n 21 | wc -l) linhas com o tail antes"
```

```figure line-range
O tail tira o começo, o head corta o fim. Quando B passa da última linha, as duas formas deixam de ser iguais.
```

Prefira a segunda, que começa sempre no lugar certo. Para as linhas de A a B, ela é `tail -n +A | head -n $((B - A + 1))`. O `sed` faz o mesmo com `sed -n '5,7p' app.log`, como você vai ver no guia de sed.

## As palavras mais frequentes

Juntando este guia com o de `sort` e `uniq`, sai a contagem de palavras do poema: uma palavra por linha, tudo em minúsculas, ordenar, contar, ordenar pela contagem e ficar com as dez primeiras. Clique em **Etapas** para ver o texto virar tabela:

```bash
tr -cs '[:alpha:]' '\n' < poema.txt | tr '[:upper:]' '[:lower:]' | sort | uniq -c | sort -k1,1nr -k2,2 | head -10
```

## Cola

```cola
tr 'abc' 'xyz' < arq         troca a por x, b por y, c por z
tr ':' '\n'                  um item por linha
tr '[:lower:]' '[:upper:]'   minúsculas para maiúsculas
tr -d '\r'                   apaga caracteres (aqui, o fim de linha do Windows)
tr -s ' '                    espreme repetições
tr -cs '[:alpha:]' '\n'      uma palavra por linha
wc arq                       linhas, palavras e bytes
wc -l  wc -w  wc -c  wc -m   só linhas / palavras / bytes / caracteres
$(( $(wc -l < arq) ))        o número sem os espaços do macOS
head -n 5                    as 5 primeiras linhas
head -c 20                   os 20 primeiros bytes
tail -n 5                    as 5 últimas linhas
tail -n +2                   da linha 2 até o fim (pula o cabeçalho)
tail -f                      segue o arquivo crescendo (Control-C para sair)
tail -n +A | head -n K       K linhas começando na linha A
```
