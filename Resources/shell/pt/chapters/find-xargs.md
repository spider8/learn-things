## Procurar pelo nome

O `find` desce por uma pasta e por todas as de dentro, e imprime cada caminho que passa nos testes que você deu. O primeiro argumento é onde começar; depois vêm os testes. Sem teste nenhum, ele lista tudo.

Os exemplos deste guia usam uma pasta `photos` com algumas subpastas, criada antes de cada um. A ordem em que o `find` visita os arquivos é a do sistema de arquivos, e não a alfabética; por isso quase todo exemplo termina com `| sort`:

```bash
#| mkdir -p photos/2025 photos/2026/christmas photos/trash
#| touch photos/2025/beach.jpg photos/2025/IMG_0042.JPG 'photos/2026/new year party.jpg' photos/2026/christmas/tree.png photos/2026/christmas/dinner.jpeg photos/trash/a.tmp photos/trash/b.tmp photos/readme.txt
#| touch -t 202501150900 photos/2025/beach.jpg photos/2025/IMG_0042.JPG
#| head -c 30000 /dev/zero > photos/2026/video.mov
find photos | sort
```

`-name` compara o nome do arquivo, sem a pasta, com um glob. O glob vai entre aspas: quem expande é o `find`, em cada pasta, e não o shell, na pasta atual. `-iname` faz o mesmo ignorando maiúsculas e minúsculas, e pega a foto da câmera:

```bash
#| mkdir -p photos/2025 photos/2026/christmas photos/trash
#| touch photos/2025/beach.jpg photos/2025/IMG_0042.JPG 'photos/2026/new year party.jpg' photos/2026/christmas/tree.png photos/2026/christmas/dinner.jpeg photos/trash/a.tmp photos/trash/b.tmp photos/readme.txt
#| touch -t 202501150900 photos/2025/beach.jpg photos/2025/IMG_0042.JPG
#| head -c 30000 /dev/zero > photos/2026/video.mov
find photos -name '*.jpg' | sort
echo "=========="
find photos -iname '*.jpg' | sort
```

Sem as aspas, se a pasta atual tiver um `.jpg`, o shell troca o glob pelo nome dele antes de o `find` ver, e a busca passa a ser por aquele nome só.

## Pelo tipo, pelo tamanho e pela data

`-type f` fica só com arquivos comuns, e `-type d`, só com pastas. `-size` compara o tamanho: `+10k` é mais de 10 KiB, e `-1M`, menos de 1 MiB. No Linux, o `find` do GNU arredonda antes para cima na unidade que você escreveu: lá, um arquivo de 2 bytes já conta como 1 MiB, e com `-1M` só os vazios passam. Uma unidade menor, como `-1024k`, serve nos dois. Sem unidade, o número conta blocos de 512 bytes, o que quase nunca é o que você quer:

```bash
#| mkdir -p photos/2025 photos/2026/christmas photos/trash
#| touch photos/2025/beach.jpg photos/2025/IMG_0042.JPG 'photos/2026/new year party.jpg' photos/2026/christmas/tree.png photos/2026/christmas/dinner.jpeg photos/trash/a.tmp photos/trash/b.tmp photos/readme.txt
#| touch -t 202501150900 photos/2025/beach.jpg photos/2025/IMG_0042.JPG
#| head -c 30000 /dev/zero > photos/2026/video.mov
find photos -type d | sort
echo "=========="
find photos -type f -size +10k
```

`-mtime` olha a data da última modificação, em dias: a fração de dia é descartada, então `+30` é há 31 dias completos ou mais, e `-1`, nas últimas 24 horas. `-newer file` fica com o que foi modificado depois de `file`. As duas fotos de 2025 tiveram a data mudada com `touch -t` quando a pasta foi criada:

```bash
#| mkdir -p photos/2025 photos/2026/christmas photos/trash
#| touch photos/2025/beach.jpg photos/2025/IMG_0042.JPG 'photos/2026/new year party.jpg' photos/2026/christmas/tree.png photos/2026/christmas/dinner.jpeg photos/trash/a.tmp photos/trash/b.tmp photos/readme.txt
#| touch -t 202501150900 photos/2025/beach.jpg photos/2025/IMG_0042.JPG
#| head -c 30000 /dev/zero > photos/2026/video.mov
find photos -type f -mtime +30 | sort
echo "=========="
find photos -type f -newer photos/2025/beach.jpg | sort
```

## A profundidade

`-maxdepth n` não desce mais que `n` níveis abaixo do ponto de partida, e `-mindepth n` ignora o que está acima de `n`. Com `-maxdepth 1`, o `find` vira um `ls` que também mostra arquivos ocultos; com `-mindepth 3`, só sobra o que está dentro de `photos/2026/christmas`:

```bash
#| mkdir -p photos/2025 photos/2026/christmas photos/trash
#| touch photos/2025/beach.jpg photos/2025/IMG_0042.JPG 'photos/2026/new year party.jpg' photos/2026/christmas/tree.png photos/2026/christmas/dinner.jpeg photos/trash/a.tmp photos/trash/b.tmp photos/readme.txt
#| touch -t 202501150900 photos/2025/beach.jpg photos/2025/IMG_0042.JPG
#| head -c 30000 /dev/zero > photos/2026/video.mov
find photos -maxdepth 1 | sort
echo "=========="
find photos -mindepth 3 -type f | sort
```

O `find` do macOS e o do Linux aceitam os dois. Ponha-os logo depois da pasta: o GNU reclama quando vêm depois de outros testes.

## Combinar testes: -o, ! e parênteses

Testes lado a lado precisam passar todos, como um `&&`. `-o` é o "ou", e `!` nega o teste seguinte. Para agrupar, os parênteses vão escapados, `\(` e `\)`, porque o shell daria outro sentido a eles:

```bash
#| mkdir -p photos/2025 photos/2026/christmas photos/trash
#| touch photos/2025/beach.jpg photos/2025/IMG_0042.JPG 'photos/2026/new year party.jpg' photos/2026/christmas/tree.png photos/2026/christmas/dinner.jpeg photos/trash/a.tmp photos/trash/b.tmp photos/readme.txt
#| touch -t 202501150900 photos/2025/beach.jpg photos/2025/IMG_0042.JPG
#| head -c 30000 /dev/zero > photos/2026/video.mov
find photos \( -name '*.jpg' -o -name '*.jpeg' \) | sort
echo "=========="
find photos -type f ! -iname '*.jp*g' | sort
```

O agrupamento importa quando há uma ação no fim. O "e" vale mais que o "ou", então `-name '*.jpg' -o -name '*.jpeg' -print` quer dizer "`*.jpg`, ou então `*.jpeg` e imprima". Só os `.jpeg` saem:

```bash
#| mkdir -p photos/2025 photos/2026/christmas photos/trash
#| touch photos/2025/beach.jpg photos/2025/IMG_0042.JPG 'photos/2026/new year party.jpg' photos/2026/christmas/tree.png photos/2026/christmas/dinner.jpeg photos/trash/a.tmp photos/trash/b.tmp photos/readme.txt
#| touch -t 202501150900 photos/2025/beach.jpg photos/2025/IMG_0042.JPG
#| head -c 30000 /dev/zero > photos/2026/video.mov
find photos -name '*.jpg' -o -name '*.jpeg' -print
```

## O caminho inteiro: -path e -prune

`-name` só vê o nome do arquivo. `-path` compara o caminho inteiro, e no glob dele o `*` atravessa barras. Para não entrar numa pasta, `-prune` corta a descida ali: "se o caminho é `photos/trash`, pare; senão, se é arquivo, imprima". Com o `-prune`, o `-print` no fim é obrigatório. O `find` só imprime por conta própria quando não há ação nenhuma escrita, e aí imprime tudo o que deu verdadeiro, inclusive a pasta cortada:

```bash
#| mkdir -p photos/2025 photos/2026/christmas photos/trash
#| touch photos/2025/beach.jpg photos/2025/IMG_0042.JPG 'photos/2026/new year party.jpg' photos/2026/christmas/tree.png photos/2026/christmas/dinner.jpeg photos/trash/a.tmp photos/trash/b.tmp photos/readme.txt
#| touch -t 202501150900 photos/2025/beach.jpg photos/2025/IMG_0042.JPG
#| head -c 30000 /dev/zero > photos/2026/video.mov
find photos -type f -path '*/christmas/*' | sort
echo "=========="
find photos -path photos/trash -prune -o -type f -print | sort
```

```figure find-walk
A pasta dos exemplos e o caminho do find. Um teste decide o que sai; o -prune decide onde ele nem entra. Troque o comando e ande pelos passos.
```

A diferença não é só no que sai, é no trabalho. Com `! -path 'photos/trash/*'` a lista seria a mesma, mas o `find` leria a pasta inteira para jogar tudo fora. O `-prune` nem abre a pasta. É o que se usa para pular `node_modules` ou `.git`, que têm milhares de arquivos, numa busca pelo projeto. Para cortar a pasta onde quer que ela esteja, troque o caminho pelo nome: `-type d -name node_modules -prune`.

## Agir sobre o que achou: -exec e -delete

`-exec command {} \;` roda o comando uma vez para cada arquivo, com `{}` trocado pelo caminho; o `\;` marca o fim do comando. Com `{} +` no fim, o `find` junta vários caminhos e roda o comando uma vez só para todos, como o `xargs` logo abaixo. Na segunda linha, um `ls` recebe as quatro fotos de uma vez e as imprime em ordem:

```bash
#| mkdir -p photos/2025 photos/2026/christmas photos/trash
#| touch photos/2025/beach.jpg photos/2025/IMG_0042.JPG 'photos/2026/new year party.jpg' photos/2026/christmas/tree.png photos/2026/christmas/dinner.jpeg photos/trash/a.tmp photos/trash/b.tmp photos/readme.txt
#| touch -t 202501150900 photos/2025/beach.jpg photos/2025/IMG_0042.JPG
#| head -c 30000 /dev/zero > photos/2026/video.mov
find photos -name '*.tmp' -exec echo vou apagar {} \; | sort
find photos -iname '*.jp*g' -exec ls {} +
```

Cada chamada é um processo criado do zero, e com muitos arquivos isso custa mais que o trabalho em si. Com 2.000 arquivos e um comando que não faz nada, `\;` levou cerca de 3 segundos no Mac em que este curso foi escrito, e `+`, menos de um centésimo:

```figure exec-one-or-many
Um processo por arquivo ou um para todos. Mude a quantidade de arquivos.
```

Use `\;` quando o comando só aceita um arquivo por vez, ou quando o `{}` precisa aparecer no meio; `+` nos outros casos.

`-delete` apaga o que achou. Rode primeiro sem ele, veja a lista, e só então acrescente o `-delete` no fim, depois de todos os testes. No começo da linha, ele apagaria tudo antes de testar qualquer coisa:

```bash
#| mkdir -p photos/2025 photos/2026/christmas photos/trash
#| touch photos/2025/beach.jpg photos/2025/IMG_0042.JPG 'photos/2026/new year party.jpg' photos/2026/christmas/tree.png photos/2026/christmas/dinner.jpeg photos/trash/a.tmp photos/trash/b.tmp photos/readme.txt
#| touch -t 202501150900 photos/2025/beach.jpg photos/2025/IMG_0042.JPG
#| head -c 30000 /dev/zero > photos/2026/video.mov
find photos -name '*.tmp' -delete
find photos/trash | sort
```

## xargs: da lista para os argumentos

Muitos comandos não leem nomes de arquivo da entrada; querem os nomes como argumentos. O `xargs` lê a entrada e chama o comando com o que leu no fim da linha de comando:

```bash
#| mkdir -p photos/2025 photos/2026/christmas photos/trash
#| touch photos/2025/beach.jpg photos/2025/IMG_0042.JPG 'photos/2026/new year party.jpg' photos/2026/christmas/tree.png photos/2026/christmas/dinner.jpeg photos/trash/a.tmp photos/trash/b.tmp photos/readme.txt
#| touch -t 202501150900 photos/2025/beach.jpg photos/2025/IMG_0042.JPG
#| head -c 30000 /dev/zero > photos/2026/video.mov
find photos -type f -size +10k | xargs wc -c
```

Ele existe também por outro motivo. O sistema limita o tamanho dos argumentos de um programa: no macOS, 1 MiB, contando as variáveis de ambiente. Um `rm $(...)` ou um `ls *` com arquivos demais passa do limite, e o programa nem começa:

```bash,falha,erro:Argument list too long
getconf ARG_MAX
/bin/echo $(seq 1 300000)
```

O `xargs` reparte a lista em quantas chamadas forem precisas. O do macOS põe no máximo 5.000 argumentos em cada uma, e os 300.000 números viram 60 chamadas, sem erro:

```bash
seq 1 300000 | xargs /bin/echo | wc -l
```

Por isso um comando que soma ou conta no fim, como `xargs wc -l`, pode imprimir mais de um `total` numa lista grande: é um por chamada.

O problema é como ele separa a entrada: em qualquer espaço ou quebra de linha, e ainda dá sentido especial a aspas, apóstrofos e barras invertidas. Um nome como `mom's cake.jpg` para tudo com `unterminated quote`. Um nome com espaço vira vários argumentos, e o comando procura arquivos que não existem:

```bash,falha,erro:No such file or directory
#| mkdir -p photos/2025 photos/2026/christmas photos/trash
#| touch photos/2025/beach.jpg photos/2025/IMG_0042.JPG 'photos/2026/new year party.jpg' photos/2026/christmas/tree.png photos/2026/christmas/dinner.jpeg photos/trash/a.tmp photos/trash/b.tmp photos/readme.txt
#| touch -t 202501150900 photos/2025/beach.jpg photos/2025/IMG_0042.JPG
#| head -c 30000 /dev/zero > photos/2026/video.mov
find photos -name '*.jpg' | xargs ls
```

A saída é separar os nomes por um caractere que nenhum nome de arquivo pode ter, o byte nulo. `-print0` faz o `find` terminar cada caminho com ele, e `-0` faz o `xargs` separar só por ele. Os dois andam juntos:

```bash
#| mkdir -p photos/2025 photos/2026/christmas photos/trash
#| touch photos/2025/beach.jpg photos/2025/IMG_0042.JPG 'photos/2026/new year party.jpg' photos/2026/christmas/tree.png photos/2026/christmas/dinner.jpeg photos/trash/a.tmp photos/trash/b.tmp photos/readme.txt
#| touch -t 202501150900 photos/2025/beach.jpg photos/2025/IMG_0042.JPG
#| head -c 30000 /dev/zero > photos/2026/video.mov
find photos -name '*.jpg' -print0 | xargs -0 ls
```

```figure xargs-batches
Onde o xargs corta a entrada e quantas vezes ele chama o comando. Só o byte nulo não aparece em caminho nenhum. Troque o nome do meio.
```

Quando a lista vem vazia, o `xargs` do macOS não chama o comando, e o do Linux (GNU) chama uma vez, sem argumento nenhum. Num script que roda nos dois, `xargs -r` pede o comportamento do macOS.

`-n 2` passa no máximo dois argumentos por chamada. `-I {}` chama o comando uma vez por linha, com `{}` trocado pela linha, em qualquer posição; o do macOS junta as palavras dela com um espaço só, então um nome com dois espaços seguidos se perde. `-J %`, que só existe no BSD, põe todos os argumentos de uma vez no lugar do `%`, útil quando eles não vão no fim, como no `mv`. `-P 4` roda até quatro chamadas ao mesmo tempo:

```bash
#| mkdir -p photos/2025 photos/2026/christmas photos/trash
#| touch photos/2025/beach.jpg photos/2025/IMG_0042.JPG 'photos/2026/new year party.jpg' photos/2026/christmas/tree.png photos/2026/christmas/dinner.jpeg photos/trash/a.tmp photos/trash/b.tmp photos/readme.txt
#| touch -t 202501150900 photos/2025/beach.jpg photos/2025/IMG_0042.JPG
#| head -c 30000 /dev/zero > photos/2026/video.mov
echo a b c d e | xargs -n 2 echo
find photos -name '*.tmp' | sort | xargs -I {} echo cp {} {}.bak
find photos -name '*.tmp' | sort | xargs -J % echo mv % photos/2026
```

## O código de saída

Quando o comando falha em algum arquivo, cada forma conta uma história diferente. `-exec ... \;` usa o resultado como um teste, e o `find` termina com 0 mesmo que todas as chamadas tenham falhado. `-exec ... +` e `xargs` terminam com 1 (o `xargs` do GNU, no Linux, usa 123):

```bash
#| mkdir -p photos/2025 photos/2026/christmas photos/trash
#| touch photos/2025/beach.jpg photos/2025/IMG_0042.JPG 'photos/2026/new year party.jpg' photos/2026/christmas/tree.png photos/2026/christmas/dinner.jpeg photos/trash/a.tmp photos/trash/b.tmp photos/readme.txt
#| touch -t 202501150900 photos/2025/beach.jpg photos/2025/IMG_0042.JPG
#| head -c 30000 /dev/zero > photos/2026/video.mov
find photos -name '*.tmp' -exec false {} \;
echo "com \\; o código é $?"
find photos -name '*.tmp' -exec false {} +
echo "com + o código é $?"
find photos -name '*.tmp' -print0 | xargs -0 false
echo "com xargs o código é $?"
```

Num script que precisa perceber a falha, com `set -e` ou com `||`, só as duas últimas servem. O `xargs` continua com as outras chamadas depois de uma que falhou, com uma exceção: se o comando sair com 255, ele para ali, e o resto da lista fica sem ser processado. O `ssh` sai com 255 quando não consegue conectar, e um laço de servidores com `xargs` acaba no primeiro que estiver fora do ar.

## Um laço para cada arquivo

Quando cada arquivo pede mais de um comando, ou uma expansão do shell, o caminho é um laço. Para ler a saída do `-print0`, o `read` precisa de `-d ''`, que o faz parar no byte nulo em vez da quebra de linha, além do `IFS=` e do `-r` do capítulo de laços. Aqui, cada `.jpeg` vira `.jpg`, com o `${f%.jpeg}` do capítulo de expansões tirando a extensão velha:

```bash
#| mkdir -p photos/2025 photos/2026/christmas photos/trash
#| touch photos/2025/beach.jpg photos/2025/IMG_0042.JPG 'photos/2026/new year party.jpg' photos/2026/christmas/tree.png photos/2026/christmas/dinner.jpeg photos/trash/a.tmp photos/trash/b.tmp photos/readme.txt
#| touch -t 202501150900 photos/2025/beach.jpg photos/2025/IMG_0042.JPG
#| head -c 30000 /dev/zero > photos/2026/video.mov
find photos -name '*.jpeg' -print0 | while IFS= read -r -d '' f; do
  mv "$f" "${f%.jpeg}.jpg"
done
find photos -name '*.jp*g' | sort
```

O `while` depois de um `|` roda num subshell, e as variáveis que ele mudar somem quando o laço acaba. Para contar ou acumular, dê a saída do `find` ao laço com `< <(...)`, a substituição de processo, e o laço roda no shell atual:

```bash
#| mkdir -p photos/2025 photos/2026/christmas photos/trash
#| touch photos/2025/beach.jpg photos/2025/IMG_0042.JPG 'photos/2026/new year party.jpg' photos/2026/christmas/tree.png photos/2026/christmas/dinner.jpeg photos/trash/a.tmp photos/trash/b.tmp photos/readme.txt
#| touch -t 202501150900 photos/2025/beach.jpg photos/2025/IMG_0042.JPG
#| head -c 30000 /dev/zero > photos/2026/video.mov
n=0
while IFS= read -r -d '' f; do
  n=$((n + 1))
done < <(find photos -type f -print0)
echo "$n arquivos"
```

Nunca escreva `for f in $(find ...)`: o resultado do `$( )` é quebrado nos espaços, e `new year party.jpg` vira três nomes.

## Cola

```cola
find folder                     tudo, recursivamente
-name '*.jpg'  -iname '*.jpg'   pelo nome (glob entre aspas)
-type f  -type d                arquivos, pastas
-size +10k  -size -1024k        maior que 10 KiB, menor que 1 MiB
-mtime +30  -mtime -1           há 31 dias ou mais, últimas 24 horas
-newer file                     modificado depois de file
-maxdepth n  -mindepth n        profundidade (logo após a pasta)
a b                             os dois (e)
a -o b                          um ou outro (ou)
! a                             negação
\( a -o b \)                    agrupar
-path '*/x/*'                   pelo caminho inteiro
-path p -prune -o ... -print    pula a pasta p
-exec cmd {} \;                 uma chamada por arquivo (esconde a falha)
-exec cmd {} +                  uma chamada para vários (código 1 se falhar)
-delete                         apaga (sempre no fim)
-print0 | xargs -0 cmd          nomes com espaço, sem susto
xargs -n 2  -I {}  -J %  -P 4   por vez, por linha, no meio, paralelo
while IFS= read -r -d '' f      laço seguro sobre find -print0
done < <(find ... -print0)      o laço no shell atual
```
