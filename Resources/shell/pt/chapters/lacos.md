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

O `read` também falha quando a última linha não termina com uma quebra de linha, e o laço a perde calado, embora ela já esteja na variável. Os arquivos gerados por programas quase sempre terminam com a quebra, mas os escritos à mão às vezes não. Se o arquivo pode vir assim, aceite também a sobra: `while IFS= read -r linha || [ -n "$linha" ]; do`.

O `<` vale para o laço inteiro, e não só para o `read`. Qualquer comando de dentro que leia a entrada padrão lê do mesmo arquivo, a partir do ponto em que o `read` parou. O `ssh` e o `ffmpeg` fazem isso, e aqui um `cat` faz o papel deles:

```bash
while IFS= read -r linha; do
  echo "li: $linha"
  cat > /dev/null
done < notas.txt
```

O laço deu uma volta só, sem erro nenhum. O `cat` levou o resto do arquivo, e o `read` seguinte encontrou o fim. O conserto é dar ao comando uma entrada só dele, vazia: `ssh "$maquina" uptime < /dev/null`.

```figure read-loop-cursor
O laço e os comandos de dentro andam com o mesmo cursor. Veja onde ele para em cada caso.
```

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

Cada parte de um pipeline roda num processo separado, um **subshell**: uma cópia do shell, que nasce com todas as variáveis do script e só muda as cópias dela. O `while` depois do `|` somou o total na cópia, e a cópia acabou junto com o pipeline; o `total` do script continuou 0. Com `< vendas.csv`, o laço roda no próprio script, e o valor fica.

```figure pipe-subshell
A mesma soma, com o cano e com o <. No cano, quem soma é uma cópia do shell, e ela acaba junto com o laço.
```

O `$( )` e os parênteses, `( … )`, também criam um subshell, e a regra é a mesma: o que muda lá dentro não volta. O capítulo de processos mostra o que ele herda e o que não.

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

Um laço de shell é lento num arquivo grande, porque o bash interpreta o corpo de novo a cada linha. Somar uma coluna de um CSV de 100.000 linhas levou aqui 0,44 segundo com `while read` e 0,06 com o `awk`. E isso sem criar nenhum processo. Um `$(basename "$nome")` no corpo custa perto de 1,4 milésimo de segundo, e em 100.000 voltas seriam mais de dois minutos. Mais importante: muita coisa que parece pedir um laço já é um comando pronto. Contar linhas que casam é `grep -c`; somar uma coluna é trabalho do `awk`; contar quantas vezes cada valor aparece é um pipeline:

```bash
tail -n +2 vendas.csv | cut -d, -f2 | sort | uniq -c
```

Clique em **Etapas** para ver o que cada parte faz: o `tail` tira o cabeçalho, o `cut` fica com a coluna da região, o `sort` junta as iguais e o `uniq -c` conta cada grupo. Os guias a fundo, depois do curso, mostram essas ferramentas uma a uma. Deixe o laço para quando cada linha pede uma decisão ou um comando diferente.

## Opções: um script que aceita -n e -v

Um script como `cabeca -v -n 3 notas.txt` recebe tudo numa lista só, e precisa separar as opções dos arquivos. O laço padrão olha o `$1`, decide com um `case` e o consome com `shift`, até encontrar algo que não é opção:

```bash
#| set -- -v -n 3 notas.txt poema.txt
linhas=10 detalhe=0
while [ $# -gt 0 ]; do
  case $1 in
    -n) [ $# -ge 2 ] || { echo "-n pede um número" >&2; exit 2; }
        linhas=$2; shift 2 ;;
    -v) detalhe=1; shift ;;
    --) shift; break ;;
    -*) echo "opção desconhecida: $1" >&2; exit 2 ;;
    *) break ;;
  esac
done
echo "linhas=$linhas detalhe=$detalhe"
echo "arquivos: $*"
```

As chaves em volta do `echo` e do `exit` agrupam os dois num comando só, para o `||` valer para ambos.

Cada ramo consome o que é seu. O `-v` é uma chave e gasta um argumento; o `-n` leva um valor e gasta dois. O `--` termina as opções, para que um arquivo possa se chamar `-estranho.txt`. A ordem dos ramos importa: o `-*` casa com todas as opções, e por isso vem depois das que o script conhece.

A conferência do `-n` não é só educação com quem digita. Com o `-n` sozinho no fim, o `shift 2` pede dois argumentos onde há um, falha **sem consumir nenhum**, e o laço olharia o mesmo `-n` para sempre.

```figure options-loop
Cada volta olha o $1, decide e consome. O que sobra depois do -- é nome de arquivo, mesmo começando com hífen.
```

Para opções de uma letra, o bash já tem esse laço quase pronto, o `getopts`. A lista `'vn:'` diz que existem `-v` e `-n`, e os dois-pontos, que o `-n` leva um valor, entregue em `$OPTARG`:

```bash
#| set -- -vn5 notas.txt
linhas=10 detalhe=0
while getopts 'vn:' opcao; do
  case $opcao in
    v) detalhe=1 ;;
    n) linhas=$OPTARG ;;
    *) exit 2 ;;
  esac
done
shift $((OPTIND - 1))
echo "linhas=$linhas detalhe=$detalhe"
echo "arquivos: $*"
```

Este exemplo recebeu `-vn5 notas.txt`. O `getopts` entende opções grudadas, trata o `--` e escreve sozinho a queixa de uma opção desconhecida ou sem valor; o ramo `*` só precisa sair. Ele não consome nada, apenas conta em `OPTIND` até onde leu, e o `shift` depois do laço é que tira as opções. O que ele não entende são nomes compridos, como `--linhas`, e para esses serve o laço de cima.

Os dois param no primeiro argumento que não é opção. Em `cabeca notas.txt -v`, o `-v` conta como nome de arquivo, assim como em muitos comandos do macOS.
