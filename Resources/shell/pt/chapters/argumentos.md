## O que chega ao script

Tudo o que você escreve depois do nome do script, na linha de comando, chega a ele como argumento. O script lê os argumentos por número: `$1` é o primeiro, `$2` o segundo, e assim por diante. `$0` é o nome com que o script foi chamado, e `$#` diz quantos argumentos vieram.

```console
$ bash relatorio.sh vendas.csv 10 "Ana Souza"
```

Nessa chamada, `$1` é `vendas.csv`, `$2` é `10` e `$3` é `Ana Souza`, com o espaço: as aspas fizeram o nome inteiro chegar como um argumento só, como no capítulo anterior.

Os exemplos daqui rodam sem argumentos. Para simular uma chamada, use `set --`: ele troca os argumentos do script pelas palavras que vierem depois dele.

```bash
set -- vendas.csv 10 "Ana Souza"
echo "script: $0"
echo "primeiro: $1"
echo "terceiro: $3"
echo "quantos: $#"
echo "quarto: [$4]"
```

Pedir um argumento que não veio, como o `$4`, dá texto vazio, igual a uma variável que não existe.

## Do décimo em diante

Depois do `$9`, o número precisa de chaves. Sem elas, o bash lê `$1` e cola um `0` depois:

```bash
set -- a b c d e f g h i j k
echo "$10"
echo "${10}"
```

## Todos de uma vez: "$@" e $*

Para passar adiante todos os argumentos, existem duas formas, e elas só se comportam bem com aspas. `"$@"` vira um argumento para cada argumento original, intacto. `$*` e `$@` sem aspas passam pela divisão em palavras e pelo glob. `"$*"` junta tudo num argumento só.

```bash
set -- "minhas férias.jpg" notas.txt
echo '"$@":'; printf '  [%s]\n' "$@"
echo '$*:'; printf '  [%s]\n' $*
echo '"$*":'; printf '  [%s]\n' "$*"
```

Só `"$@"` entregou os dois nomes como chegaram. Sem aspas, `minhas férias.jpg` virou duas palavras; com `"$*"`, os dois nomes viraram um.

O `"$*"` tem seu uso quando você quer mesmo um texto só. Ele junta os argumentos com o primeiro caractere da variável `IFS`, que normalmente é o espaço:

```bash
set -- ana bruno carla
IFS=,
echo "convidados: $*"
```

Mudar o `IFS` assim vale para o resto do script, e afeta toda divisão em palavras dali em diante. Faça isso no fim, ou guarde o valor antigo para pôr de volta.

O uso mais comum de `"$@"` é repassar os argumentos para outro comando sem estragar nenhum. Este script se comporta como o `grep` e só acrescenta um passo depois:

```bash
set -- ,Sul, vendas.csv
grep "$@" | cut -d, -f3,4
```

## shift: consumindo os argumentos

`shift` descarta o `$1` e anda com os outros uma posição: o `$2` vira `$1`, o `$3` vira `$2`, e o `$#` diminui um. É o jeito de tratar o primeiro argumento à parte e deixar o resto em `"$@"`:

```bash
set -- Compras arroz feijão café
titulo=$1
shift
echo "título: $titulo"
echo "sobraram $#: $*"
```

`shift 2` descarta dois de uma vez. Com zero argumentos, o `shift` não faz nada e termina com código 1.

## Valor padrão

Um argumento opcional precisa de um valor quando não vem. `${1:-padrão}` vale o `$1` se ele tiver algum texto, e `padrão` se estiver vazio ou não existir:

```bash
set --
nome=${1:-mundo}
linhas=${2:-2}
echo "Olá, $nome! Mostrando $linhas linhas:"
head -n "$linhas" poema.txt
```

O `:-` funciona com qualquer variável, não só com argumentos: `${saida:-resultado.txt}`. Ele não muda a variável, só o que aparece naquele lugar. Sem os dois-pontos, `${1-padrão}`, o padrão só entra quando o argumento não veio; um argumento vazio, `""`, fica vazio.

## A mensagem de uso

Um script que precisa de argumentos deve dizer como ser chamado quando eles faltam. A convenção é uma linha que começa com `uso:` (em inglês, `usage:`), escrita na saída de erro, e o código de saída 2, o mesmo que os comandos do próprio bash usam para "chamado do jeito errado":

```bash,falha
set --
if [ $# -eq 0 ]; then
  echo "uso: $0 arquivo [linhas]" >&2
  exit 2
fi
echo "lendo $1"
```

O `if` e o `[ ]` são assunto do próximo capítulo; por ora, leia a primeira linha como "se o número de argumentos é zero". Os colchetes em `[linhas]` são a convenção para "opcional", e o `$0` mostra o nome com que o script foi chamado, então a mensagem continua certa se alguém renomear o arquivo.

A mensagem vai para a saída de erro para não se misturar com o resultado de quem usa o script num pipeline, e o código 2 deixa quem chamou distinguir "faltou argumento" de "o arquivo não existe", que costuma ser 1.
