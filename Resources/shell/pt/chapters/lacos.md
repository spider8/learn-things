## for numa lista

O `for` roda o mesmo bloco uma vez para cada palavra de uma lista, com a variável valendo uma palavra de cada vez. O bloco vai entre `do` e `done`:

```bash
for fruta in maçã banana "fruta do conde"; do
  echo "Gosto de $fruta."
done
```

A lista segue as regras de sempre: as aspas mantêm `fruta do conde` como uma palavra só. A lista mais comum num script é a dos argumentos, e aí a forma certa é `"$@"`, com aspas, pelo motivo que o capítulo de argumentos mostrou:

```bash
set -- notas.txt "minhas férias.jpg" vendas.csv
for arquivo in "$@"; do
  echo "argumento: $arquivo"
done
```

`for arquivo; do`, sem o `in`, é um atalho para o mesmo `for arquivo in "$@"; do`.

## for com glob

Um padrão como `*.jpg` na lista vira os nomes dos arquivos que casam com ele, em ordem alfabética. Cada nome chega inteiro à variável, mesmo com espaço, porque o glob acontece depois da divisão em palavras. Numa pasta com `praia.jpg`, `minhas férias.jpg`, `serra.png` e `notas.txt`:

```bash
#| mkdir fotos && cd fotos && touch praia.jpg "minhas férias.jpg" serra.png notas.txt
for foto in *.jpg; do
  echo "foto: $foto"
done
```

Por isso o jeito de percorrer arquivos é o glob, e não `for f in $(ls)`: a saída do `ls` é texto, e passaria pela divisão em palavras, partindo `minhas férias.jpg` em dois.

Quando nada casa, o bash deixa o padrão como está, e o laço roda uma vez com o próprio `*.gif` na variável. `shopt -s nullglob` muda isso: um padrão sem resultado vira uma lista vazia, e o laço não roda.

```bash
#| mkdir fotos && cd fotos && touch praia.jpg serra.png
for foto in *.gif; do
  echo "foto: $foto"
done
shopt -s nullglob
for foto in *.gif; do
  echo "foto: $foto"
done
echo "fim"
```

## Contando: for (( )) e seq

Para repetir um número de vezes, o bash tem o `for` no estilo do C, com a mesma aritmética do `(( ))`: o valor inicial, a condição para continuar e o passo. Outra forma é a lista que o `seq` imprime: `seq 2 2 8` conta de 2 até 8, de 2 em 2.

```bash
for (( i = 1; i <= 3; i++ )); do
  echo "rodada $i"
done
for n in $(seq 2 2 8); do
  printf '%s ' "$n"
done
echo
```

O `$(seq ...)` sem aspas é de propósito: a divisão em palavras é que separa os números. Você também vai ver `{1..5}`, que o bash expande para `1 2 3 4 5`; ele só aceita números escritos direto, e não variáveis. Cuidado com o `seq` quando o limite pode ser zero: no macOS, `seq 1 0` conta para trás e imprime `1` e `0`, enquanto o `for (( ))` não dá volta nenhuma.

## while read: um arquivo linha a linha

O `while` roda o bloco enquanto o comando dele der certo. Com o `read`, que falha quando a entrada acaba, ele lê um arquivo inteiro, uma linha por volta. O arquivo entra com `<` depois do `done`, e o laço todo lê dele:

```bash
n=0
while IFS= read -r linha; do
  n=$((n + 1))
  echo "$n: $linha"
done < notas.txt
echo "$n linhas"
```

O `read` também falha quando a última linha não termina com uma quebra de linha, e o laço a perde calado, embora ela já esteja na variável. Se o arquivo pode vir assim, aceite também a sobra: `while IFS= read -r linha || [ -n "$linha" ]; do`.

Com mais de um nome, o `read` divide cada linha em campos, como no capítulo de variáveis:

```bash
while read -r nome n1 n2 n3; do
  echo "$nome tirou $n1 na primeira prova"
done < notas.txt
```

Para um CSV, o separador é a vírgula: `IFS=,` antes do `read` troca o separador só para ele. O cabeçalho também passa pelo laço, mas a linha dele não tem `Norte` e não aparece:

```bash
while IFS=, read -r data regiao produto quantidade preco; do
  if [ "$regiao" = Norte ]; then
    echo "$data: $quantidade x $produto"
  fi
done < vendas.csv
```

Se a última linha do arquivo não terminar com uma quebra de linha, o `read` a lê mas devolve falha, e o laço pula essa linha. Os arquivos gerados por programas quase sempre terminam com a quebra, mas os escritos à mão às vezes não.

## O cano que perde a variável

Ler com `cat arquivo | while` parece o mesmo que `while ... done < arquivo`, e quase é. A diferença aparece quando o laço muda uma variável:

```bash
total=0
cat vendas.csv | while IFS=, read -r data regiao produto quantidade preco; do
  if [ "$regiao" = Sul ]; then total=$((total + quantidade)); fi
done
echo "pelo cano: $total"
total=0
while IFS=, read -r data regiao produto quantidade preco; do
  if [ "$regiao" = Sul ]; then total=$((total + quantidade)); fi
done < vendas.csv
echo "com <: $total"
```

Cada parte de um pipeline roda num processo separado, uma cópia do shell. O `while` depois do `|` somou o total na cópia dele, e a cópia acabou junto com o pipeline; o `total` do script continuou 0. Com `< vendas.csv`, o laço roda no próprio script, e o valor fica.

Quando os dados vêm de um comando e não de um arquivo, `done < <(comando)` mantém o laço no script: o `<(comando)` se comporta como um arquivo com a saída do comando. No bash 4.2 em diante existe também `shopt -s lastpipe`, que roda a última parte do pipeline no próprio shell; no 3.2 do macOS ele não existe.

## break e continue

`continue` pula para a próxima volta do laço, e `break` sai dele de vez. Este laço passa pelas linhas de `INFO` sem fazer nada, mostra os avisos e para no primeiro erro:

```bash
while read -r data hora nivel resto; do
  [ "$nivel" = INFO ] && continue
  echo "$hora $nivel $resto"
  [ "$nivel" = ERROR ] && break
done < app.log
```

O `continue` é o jeito comum de ignorar linhas vazias e comentários num arquivo de configuração: `case $linha in '#'* | '') continue ;; esac` logo no começo do laço.

## Quando não escrever o laço

Um laço de shell roda os comandos de dentro uma vez por linha, e isso é lento num arquivo grande. Mais importante: muita coisa que parece pedir um laço já é um comando pronto. Contar linhas que casam é `grep -c`; somar uma coluna é trabalho do `awk`; contar quantas vezes cada valor aparece é um pipeline:

```bash
tail -n +2 vendas.csv | cut -d, -f2 | sort | uniq -c
```

Clique em **Etapas** para ver o que cada parte faz: o `tail` tira o cabeçalho, o `cut` fica com a coluna da região, o `sort` junta as iguais e o `uniq -c` conta cada grupo. Os guias a fundo, depois do curso, mostram essas ferramentas uma a uma. Deixe o laço para quando cada linha pede uma decisão ou um comando diferente.
