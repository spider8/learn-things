## set -e: parar no primeiro erro

Por padrão, o bash segue para a próxima linha mesmo quando um comando falha, como você viu no primeiro capítulo. Num script que copia, apaga ou move arquivos, seguir em frente depois de uma falha costuma piorar as coisas. `set -e` muda isso: o script termina assim que um comando falha, com o código desse comando.

```bash,falha
set -e
echo "copiando..."
cp nao-existe.txt copia.txt
echo "esta linha não roda"
```

O `set -e` tem limites, e eles surpreendem. Ele só age quando **ninguém está olhando o código**. Um comando que está sendo testado não conta: a condição de um `if` ou de um `while`, o lado esquerdo de um `&&` ou de um `||`, um comando depois de `!`. Faz sentido, porque ali a falha é uma resposta esperada. O problema é que isso vale também para tudo o que roda dentro de uma função chamada nesses lugares:

```bash
set -e
verificar() {
  false
  echo "a função seguiu depois do false"
}
if verificar; then echo "e o if achou que deu certo"; fi
grep -q zelia notas.txt && echo "achou"
echo "o script chegou ao fim"
```

Dentro do `if`, o `false` da função não encerrou nada, e a função terminou com o código do `echo`, que deu certo. O `grep` que não achou `zelia` também passou, por estar à esquerda do `&&`.

Essa mesma linha derruba o script quando é a **última** de uma função. Ela passa, a função termina com o código 1 do `grep`, e quem a chamou sozinha numa linha não estava olhando. É o acidente mais comum com `set -e`, e o conserto é terminar a função com um `if`, que devolve 0 quando a condição é falsa.

Há ainda os lugares onde a falha se perde no caminho. O `$( )` não herda o `set -e` do script: um comando que falha no meio dele não o encerra, e só o código do último conta. `local saida=$(comando)` esconde a falha, porque o código que vale é o do `local`. E o código de um `<(comando)` ninguém recolhe:

```bash,erro:No such file
set -e
x=$(false; echo "depois")
echo "x vale $x"
while read -r linha; do echo "$linha"; done < <(ls nao-existe.txt)
echo "o ls falhou, e o script continua"
```

```figure errexit-or-not
Com set -e, esta linha derruba o script? Aposte antes de ver. Nas que passam, ou alguém já olhou o código, ou ele se perdeu no caminho.
```

Trate o `set -e` como uma rede de proteção, e não como o jeito de cuidar dos erros. O que pode falhar de forma esperada continua merecendo o seu `if` ou o seu `|| erro "..."`.

## set -u e set -o pipefail

`set -u` faz o bash tratar uma variável que não existe como erro, em vez de trocá-la por texto vazio. Um nome digitado errado deixa de passar em silêncio:

```bash,falha,erro:unbound variable
set -u
arquivo_saida=relatorio.txt
echo "gravando em $arquivo_saisa"
echo "esta linha não roda"
```

Com `set -u`, um argumento opcional precisa do valor padrão do capítulo de argumentos: `${1:-}`, com o padrão vazio, quando você só quer testar se ele veio. E lembre do array vazio no bash 3.2, do capítulo anterior.

O `set -u` só pega a variável que **não existe**. Uma que existe e está vazia passa, e há um caso em que isso custa caro. Aqui o `echo` mostra o comando em vez de rodá-lo:

```bash
set -u
pasta=""
echo rm -rf "$pasta/tmp"
```

A pasta que deveria vir antes de `/tmp` sumiu, e o comando apagaria a `/tmp` do sistema. Com `"$pasta/"*`, seria tudo o que existe na raiz do disco. Antes de um `rm -rf`, escreva `"${pasta:?}"`, do capítulo de expansões: com a variável vazia, o script para ali, com uma mensagem.

`set -o pipefail` resolve o pipeline que esconde a falha: o código dele passa a ser o do último comando que falhou, e não o do último comando.

```bash
grep Leste vendas.csv | sort
echo "sem pipefail: $?"
set -o pipefail
grep Leste vendas.csv | sort
echo "com pipefail: $?"
```

## O trio, e quando ele atrapalha

Muitos scripts começam com as três opções juntas, `set -euo pipefail`. É um bom ponto de partida, desde que você conheça os lugares em que ele derruba um script que estava certo. O mais comum é um comando que "falha" quando não acha nada, como o `grep`. Este script morre em silêncio na quarta linha, sem nenhuma mensagem, porque o `grep -c` devolve 1 quando a contagem é zero:

```bash,falha
set -euo pipefail
sul=$(grep -c ,Sul, vendas.csv)
echo "Sul: $sul"
leste=$(grep -c ,Leste, vendas.csv)
echo "Leste: $leste"
```

Quando "não achou" é uma resposta válida, diga isso ao bash. `|| true` aceita a falha naquele ponto, e um `if` já é um teste, que o `set -e` deixa em paz. O `|| true` tem um preço: ele também engole os erros de verdade, como o código 2 do `grep` quando o arquivo não existe. Para aceitar só o "não achou", que é o código 1, escreva `|| [ $? -eq 1 ]` no fim da atribuição, fora do `$( )`:

```bash
set -euo pipefail
leste=$(grep -c ,Leste, vendas.csv || true)
echo "Leste: $leste"
if grep -q ,Norte, vendas.csv; then
  echo "houve vendas no Norte"
fi
```

Outros dois casos para conhecer. `(( n++ ))` com `n` valendo 0 dá o código 1, porque a expressão vale zero, e do bash 4.1 em diante isso encerra o script, assim como um `[[ a = b ]]` sozinho na linha. O 3.2 do macOS segue adiante nos dois, então o defeito só aparece em outra máquina; `n=$((n + 1))` funciona em todas. E com `pipefail`, `comando | head -n 1` falha com 141 quando a saída não cabe no cano, porque o SIGPIPE mata quem escreve depois que o `head` foi embora. Com pouca saída dá 0, e é por isso que esse defeito passa nos testes.

## Limpar ao sair: trap e mktemp

Um script que cria arquivos temporários precisa apagá-los ao terminar, inclusive quando termina por um erro no meio. `trap 'comandos' EXIT` registra comandos que o bash roda na saída do script: no fim normal, num erro ou num Ctrl-C. Só um `kill -9` não dá essa chance. E o `mktemp` cria o arquivo temporário com um nome que nenhum outro processo está usando:

```bash
temporario=$(mktemp "${TMPDIR:-/tmp}/relatorio.XXXXXX")
trap 'rm -f "$temporario"; echo "temporário apagado"' EXIT
grep ,Sul, vendas.csv > "$temporario"
echo "$(grep -c . "$temporario") vendas no Sul"
```

O `mktemp` troca os `X` do fim por letras ao acaso, cria o arquivo vazio e imprime o caminho. A forma com o modelo completo funciona no macOS e no Linux; no macOS, `mktemp -t relatorio` faz o mesmo na pasta de temporários, mas o `-t` do GNU tem outro significado. Para uma pasta temporária, `mktemp -d`. As aspas simples no `trap` adiam a leitura de `$temporario` para a hora da saída.

O `trap` também roda quando o `set -e` encerra o script. Numa saída normal, num erro ou num Ctrl-C, o `$?` dentro dele é o código com que o script está saindo:

```bash,falha
set -e
trap 'echo "limpeza feita, código $?"' EXIT
echo "trabalhando..."
false
echo "esta linha não roda"
```

Um sinal muda a hora em que isso acontece. Sem um `trap` para o TERM, o bash sai assim que o recebe e o `trap` de EXIT roda na saída, só que o comando que estava na frente continua rodando, sozinho. Com um `trap` para o TERM, o bash guarda o sinal até esse comando terminar, porque só roda um `trap` entre um comando e outro. Se o script precisa responder na hora, ponha o comando demorado em segundo plano e espere com `wait`, que um sinal interrompe.

```figure trap-timeline
O mesmo script com seis finais diferentes. Veja quem recebe o sinal, quando o trap roda e com que código.
```

O EXIT rodar quando chega um INT, um TERM ou um HUP é coisa do bash. O `zsh` e o `dash`, que é o `sh` de muitos Linux, não o rodam quando um TERM os mata.

## Gravar sem deixar pela metade

`comando > servidor.conf` esvazia o arquivo antes de o comando começar. Enquanto ele escreve, quem lê encontra um pedaço, e se ele falha no meio, a versão antiga já não existe. O remédio é escrever em outro arquivo e, quando estiver pronto, dar a ele o nome do primeiro:

```bash
alvo=servidor.conf
temporario=$(mktemp "$alvo.XXXXXX")
trap 'rm -f "$temporario"' EXIT
sed 's/^porta = .*/porta = 9090/' "$alvo" > "$temporario"
mv "$temporario" "$alvo"
grep porta "$alvo"
```

O `mv` dentro do mesmo disco não copia nada, só troca o nome, e faz isso de uma vez. Quem abrir o arquivo encontra a versão velha inteira ou a nova inteira. Quem já o tinha aberto continua lendo a velha até fechar.

```figure temp-then-rename
O que outro programa vê enquanto o seu escreve. Com o mv, ou a versão velha inteira, ou a nova inteira.
```

O temporário precisa nascer na **mesma pasta** do alvo, e por isso o modelo do `mktemp` começa com `$alvo`. Entre um disco e outro, o `mv` vira uma cópia, e a troca deixa de ser de uma vez. E há um detalhe de permissão: o `mktemp` cria o arquivo só para você, `rw-------`, e o `mv` leva essa permissão junto. Se outro usuário lê o arquivo, faça `chmod 644 "$temporario"` antes do `mv`.

Depois do `mv`, o `rm -f` do `trap` não acha mais nada para apagar, e não reclama.

## Mensagens que ajudam

Quando um script falha, quem lê a mensagem precisa saber quem reclamou e de quê. A convenção dos comandos do sistema é começar com o nome do programa: `ls: nao-existe.txt: No such file or directory`. `${0##*/}`, o corte do capítulo de expansões, dá o nome do script sem a pasta.

O `set -e` não segue essa convenção: ele encerra o script calado. O `trap … ERR` roda nesse momento, e pode dizer a linha e o comando:

```bash,falha
set -e
trap 'echo "linha $LINENO: $BASH_COMMAND falhou" >&2' ERR
total=$(grep -c ,Leste, vendas.csv)
echo "esta linha não roda"
```

O script tinha parado sem explicação, e agora há uma linha para olhar. Para que o aviso valha também dentro das funções, use `set -E`.

Antes de começar o trabalho, confira o que o script precisa. `command -v` diz se um comando existe, sem rodá-lo; ele é parte do bash, e mais confiável que o `which`, que muda de sistema para sistema:

```bash,falha
erro() {
  echo "${0##*/}: $*" >&2
  exit 1
}
command -v awk > /dev/null || erro "precisa do awk"
command -v pandoc > /dev/null || erro "precisa do pandoc, que não está instalado"
echo "esta linha não roda"
```

Dê aos códigos de saída um significado fixo e use sempre os mesmos. A convenção mais seguida: 0 para sucesso, 1 para uma falha comum (um arquivo que não existe, um dado inválido) e 2 para o script chamado do jeito errado, com a mensagem de `uso:`. O bash reserva os maiores: 126 para um arquivo que não pode ser executado, 127 para um comando que não existe, e 128 mais o número do sinal para um processo morto por ele, como 130 para o Ctrl-C.

## Depurar com bash -x

Quando um script faz algo diferente do que você esperava, `bash -x` mostra cada comando antes de rodá-lo, já com as variáveis trocadas pelos valores, e com um `+ ` na frente. O rastro vai para a saída de erro, separado da saída do script:

```bash,rastro:+ nome=Ana
cat > saudacao.sh <<'FIM'
nome=${1:-mundo}
echo "Olá, $nome"
FIM
bash -x saudacao.sh Ana
```

Para olhar só um trecho, ligue o rastro com `set -x` antes dele e desligue com `set +x` depois. No rastro de um laço, cada volta aparece com os valores daquela volta:

```bash,rastro:+ total=7
total=0
set -x
for n in 3 4; do total=$((total + n)); done
set +x
echo "total: $total"
```

O `shellcheck` encontra muitos desses problemas sem rodar nada: variáveis sem aspas, `$*` onde devia ser `"$@"`, um `cd` sem `|| exit`. Ele não vem com o macOS (instale com `brew install shellcheck`), e quando ele está instalado, o app mostra os avisos dele no Rascunho. Cada aviso tem um código, como `SC2086`, com uma página que explica o porquê:

```console
$ shellcheck relatorio.sh

In relatorio.sh line 3:
cat $arquivo
    ^------^ SC2086 (info): Double quote to prevent globbing and word splitting.
```

## Um script completo

Este script junta o curso. Ele recebe um CSV de vendas e quantas regiões mostrar, valida os argumentos, confere o que precisa, usa um temporário que se apaga sozinho, guarda as regiões num array, soma cada uma com uma função e termina com um pipeline. Aqui ele roda como se fosse chamado com `vendas.csv 3`:

```bash
#!/bin/bash
# resumo.sh: as regiões que mais venderam num CSV de vendas
set -euo pipefail

uso() {
  echo "uso: ${0##*/} arquivo.csv [quantas]" >&2
  exit 2
}
erro() {
  echo "${0##*/}: $*" >&2
  exit 1
}

#| set -- vendas.csv 3
[ $# -ge 1 ] || uso
csv=$1
quantas=${2:-3}
numero='^[1-9][0-9]*$'
[[ $quantas =~ $numero ]] || uso
[ -r "$csv" ] || erro "não consigo ler $csv"
command -v awk > /dev/null || erro "precisa do awk"

temporario=$(mktemp "${TMPDIR:-/tmp}/resumo.XXXXXX")
trap 'rm -f "$temporario"' EXIT

regioes=()
while IFS= read -r regiao; do
  regioes+=("$regiao")
done < <(tail -n +2 "$csv" | cut -d, -f2 | sort -u)
[ ${#regioes[@]} -gt 0 ] || erro "nenhuma venda em $csv"

total_de() {
  awk -F, -v r="$1" '$2 == r { soma += $4 } END { print soma + 0 }' "$csv"
}

for regiao in "${regioes[@]}"; do
  printf '%s %s\n' "$(total_de "$regiao")" "$regiao"
done > "$temporario"

sort -rn "$temporario" | head -n "$quantas"
```

Repare no laço que lê as regiões. Ele recebe a lista de um `<( )`, e se o `cut` falhasse, nem o `set -e` nem o `pipefail` notariam. O script se protege por fora: o `[ -r "$csv" ]` confere o arquivo antes, e o teste do array vazio confere o resultado depois.

Clique em **Etapas** para ver todas as regiões em ordem, antes de o `head` ficar só com as primeiras. Os guias a fundo, a seguir, mostram uma por uma as ferramentas que apareceram aqui só de passagem: `grep`, `sed`, `awk`, `sort`, `cut` e as outras.
