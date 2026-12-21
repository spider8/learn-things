## Procurar pelo nome

O `find` desce por uma pasta e por todas as de dentro, e imprime cada caminho que passa nos testes que você deu. O primeiro argumento é onde começar; depois vêm os testes. Sem teste nenhum, ele lista tudo.

Os exemplos deste guia usam uma pasta `fotos` com algumas subpastas, criada antes de cada um. A ordem em que o `find` visita os arquivos é a do sistema de arquivos, e não a alfabética; por isso quase todo exemplo termina com `| sort`:

```bash
#| mkdir -p fotos/2025 fotos/2026/natal fotos/lixo
#| touch fotos/2025/praia.jpg fotos/2025/IMG_0042.JPG 'fotos/2026/festa de ano.jpg' fotos/2026/natal/arvore.png fotos/2026/natal/ceia.jpeg fotos/lixo/a.tmp fotos/lixo/b.tmp fotos/leia-me.txt
#| touch -t 202501150900 fotos/2025/praia.jpg fotos/2025/IMG_0042.JPG
#| head -c 30000 /dev/zero > fotos/2026/video.mov
find fotos | sort
```

`-name` compara o nome do arquivo, sem a pasta, com um glob. O glob vai entre aspas: quem expande é o `find`, em cada pasta, e não o shell, na pasta atual. `-iname` faz o mesmo ignorando maiúsculas e minúsculas, e pega a foto da câmera:

```bash
#| mkdir -p fotos/2025 fotos/2026/natal fotos/lixo
#| touch fotos/2025/praia.jpg fotos/2025/IMG_0042.JPG 'fotos/2026/festa de ano.jpg' fotos/2026/natal/arvore.png fotos/2026/natal/ceia.jpeg fotos/lixo/a.tmp fotos/lixo/b.tmp fotos/leia-me.txt
#| touch -t 202501150900 fotos/2025/praia.jpg fotos/2025/IMG_0042.JPG
#| head -c 30000 /dev/zero > fotos/2026/video.mov
find fotos -name '*.jpg' | sort
echo "=========="
find fotos -iname '*.jpg' | sort
```

Sem as aspas, se a pasta atual tiver um `.jpg`, o shell troca o glob pelo nome dele antes de o `find` ver, e a busca passa a ser por aquele nome só.

## Pelo tipo, pelo tamanho e pela data

`-type f` fica só com arquivos comuns, e `-type d`, só com pastas. `-size` compara o tamanho, arredondado para cima na unidade que você escreveu: `+10k` é mais de 10 KiB. O arredondamento pega quem escreve `-1M` esperando "menos de 1 MiB": um arquivo de 2 bytes já conta como 1 MiB, e só os vazios passam. Use uma unidade menor, como `-1024k`. Sem unidade, o número conta blocos de 512 bytes, o que quase nunca é o que você quer:

```bash
#| mkdir -p fotos/2025 fotos/2026/natal fotos/lixo
#| touch fotos/2025/praia.jpg fotos/2025/IMG_0042.JPG 'fotos/2026/festa de ano.jpg' fotos/2026/natal/arvore.png fotos/2026/natal/ceia.jpeg fotos/lixo/a.tmp fotos/lixo/b.tmp fotos/leia-me.txt
#| touch -t 202501150900 fotos/2025/praia.jpg fotos/2025/IMG_0042.JPG
#| head -c 30000 /dev/zero > fotos/2026/video.mov
find fotos -type d | sort
echo "=========="
find fotos -type f -size +10k
```

`-mtime` olha a data da última modificação, em dias: a fração de dia é descartada, então `+30` é há 31 dias completos ou mais, e `-1`, nas últimas 24 horas. `-newer arq` fica com o que foi modificado depois de `arq`. As duas fotos de 2025 tiveram a data mudada com `touch -t` quando a pasta foi criada:

```bash
#| mkdir -p fotos/2025 fotos/2026/natal fotos/lixo
#| touch fotos/2025/praia.jpg fotos/2025/IMG_0042.JPG 'fotos/2026/festa de ano.jpg' fotos/2026/natal/arvore.png fotos/2026/natal/ceia.jpeg fotos/lixo/a.tmp fotos/lixo/b.tmp fotos/leia-me.txt
#| touch -t 202501150900 fotos/2025/praia.jpg fotos/2025/IMG_0042.JPG
#| head -c 30000 /dev/zero > fotos/2026/video.mov
find fotos -type f -mtime +30 | sort
echo "=========="
find fotos -type f -newer fotos/2025/praia.jpg | sort
```

## A profundidade

`-maxdepth n` não desce mais que `n` níveis abaixo do ponto de partida, e `-mindepth n` ignora o que está acima de `n`. Com `-maxdepth 1`, o `find` vira um `ls` que também mostra arquivos ocultos; com `-mindepth 3`, só sobra o que está dentro de `fotos/2026/natal`:

```bash
#| mkdir -p fotos/2025 fotos/2026/natal fotos/lixo
#| touch fotos/2025/praia.jpg fotos/2025/IMG_0042.JPG 'fotos/2026/festa de ano.jpg' fotos/2026/natal/arvore.png fotos/2026/natal/ceia.jpeg fotos/lixo/a.tmp fotos/lixo/b.tmp fotos/leia-me.txt
#| touch -t 202501150900 fotos/2025/praia.jpg fotos/2025/IMG_0042.JPG
#| head -c 30000 /dev/zero > fotos/2026/video.mov
find fotos -maxdepth 1 | sort
echo "=========="
find fotos -mindepth 3 -type f | sort
```

O `find` do macOS e o do Linux aceitam os dois. Ponha-os logo depois da pasta: o GNU reclama quando vêm depois de outros testes.

## Combinar testes: -o, ! e parênteses

Testes lado a lado precisam passar todos, como um `&&`. `-o` é o "ou", e `!` nega o teste seguinte. Para agrupar, os parênteses vão escapados, `\(` e `\)`, porque o shell daria outro sentido a eles:

```bash
#| mkdir -p fotos/2025 fotos/2026/natal fotos/lixo
#| touch fotos/2025/praia.jpg fotos/2025/IMG_0042.JPG 'fotos/2026/festa de ano.jpg' fotos/2026/natal/arvore.png fotos/2026/natal/ceia.jpeg fotos/lixo/a.tmp fotos/lixo/b.tmp fotos/leia-me.txt
#| touch -t 202501150900 fotos/2025/praia.jpg fotos/2025/IMG_0042.JPG
#| head -c 30000 /dev/zero > fotos/2026/video.mov
find fotos \( -name '*.jpg' -o -name '*.jpeg' \) | sort
echo "=========="
find fotos -type f ! -iname '*.jp*g' | sort
```

O agrupamento importa quando há uma ação no fim. O "e" vale mais que o "ou", então `-name '*.jpg' -o -name '*.jpeg' -print` quer dizer "`*.jpg`, ou então `*.jpeg` e imprima". Só os `.jpeg` saem:

```bash
#| mkdir -p fotos/2025 fotos/2026/natal fotos/lixo
#| touch fotos/2025/praia.jpg fotos/2025/IMG_0042.JPG 'fotos/2026/festa de ano.jpg' fotos/2026/natal/arvore.png fotos/2026/natal/ceia.jpeg fotos/lixo/a.tmp fotos/lixo/b.tmp fotos/leia-me.txt
#| touch -t 202501150900 fotos/2025/praia.jpg fotos/2025/IMG_0042.JPG
#| head -c 30000 /dev/zero > fotos/2026/video.mov
find fotos -name '*.jpg' -o -name '*.jpeg' -print
```

## O caminho inteiro: -path e -prune

`-name` só vê o nome do arquivo. `-path` compara o caminho inteiro, e no glob dele o `*` atravessa barras. Para não entrar numa pasta, `-prune` corta a descida ali: "se o caminho é `fotos/lixo`, pare; senão, se é arquivo, imprima". Com o `-prune`, o `-print` no fim é obrigatório, senão a pasta cortada também sai:

```bash
#| mkdir -p fotos/2025 fotos/2026/natal fotos/lixo
#| touch fotos/2025/praia.jpg fotos/2025/IMG_0042.JPG 'fotos/2026/festa de ano.jpg' fotos/2026/natal/arvore.png fotos/2026/natal/ceia.jpeg fotos/lixo/a.tmp fotos/lixo/b.tmp fotos/leia-me.txt
#| touch -t 202501150900 fotos/2025/praia.jpg fotos/2025/IMG_0042.JPG
#| head -c 30000 /dev/zero > fotos/2026/video.mov
find fotos -type f -path '*/natal/*' | sort
echo "=========="
find fotos -path fotos/lixo -prune -o -type f -print | sort
```

É o que se usa para pular `node_modules` ou `.git` numa busca pelo projeto.

## Agir sobre o que achou: -exec e -delete

`-exec comando {} \;` roda o comando uma vez para cada arquivo, com `{}` trocado pelo caminho; o `\;` marca o fim do comando. Com `{} +` no fim, o `find` junta vários caminhos e roda o comando uma vez só para todos, como o `xargs` logo abaixo. É bem mais rápido com muitos arquivos. Na segunda linha, um `ls` recebe as quatro fotos de uma vez e as imprime em ordem:

```bash
#| mkdir -p fotos/2025 fotos/2026/natal fotos/lixo
#| touch fotos/2025/praia.jpg fotos/2025/IMG_0042.JPG 'fotos/2026/festa de ano.jpg' fotos/2026/natal/arvore.png fotos/2026/natal/ceia.jpeg fotos/lixo/a.tmp fotos/lixo/b.tmp fotos/leia-me.txt
#| touch -t 202501150900 fotos/2025/praia.jpg fotos/2025/IMG_0042.JPG
#| head -c 30000 /dev/zero > fotos/2026/video.mov
find fotos -name '*.tmp' -exec echo vou apagar {} \; | sort
find fotos -iname '*.jp*g' -exec ls {} +
```

`-delete` apaga o que achou. Rode primeiro sem ele, veja a lista, e só então acrescente o `-delete` no fim, depois de todos os testes. No começo da linha, ele apagaria tudo antes de testar qualquer coisa:

```bash
#| mkdir -p fotos/2025 fotos/2026/natal fotos/lixo
#| touch fotos/2025/praia.jpg fotos/2025/IMG_0042.JPG 'fotos/2026/festa de ano.jpg' fotos/2026/natal/arvore.png fotos/2026/natal/ceia.jpeg fotos/lixo/a.tmp fotos/lixo/b.tmp fotos/leia-me.txt
#| touch -t 202501150900 fotos/2025/praia.jpg fotos/2025/IMG_0042.JPG
#| head -c 30000 /dev/zero > fotos/2026/video.mov
find fotos -name '*.tmp' -delete
find fotos/lixo | sort
```

## xargs: da lista para os argumentos

Muitos comandos não leem nomes de arquivo da entrada; querem os nomes como argumentos. O `xargs` lê a entrada e chama o comando com o que leu no fim da linha de comando:

```bash
#| mkdir -p fotos/2025 fotos/2026/natal fotos/lixo
#| touch fotos/2025/praia.jpg fotos/2025/IMG_0042.JPG 'fotos/2026/festa de ano.jpg' fotos/2026/natal/arvore.png fotos/2026/natal/ceia.jpeg fotos/lixo/a.tmp fotos/lixo/b.tmp fotos/leia-me.txt
#| touch -t 202501150900 fotos/2025/praia.jpg fotos/2025/IMG_0042.JPG
#| head -c 30000 /dev/zero > fotos/2026/video.mov
find fotos -type f -size +10k | xargs wc -c
```

O problema é como ele separa a entrada: em qualquer espaço ou quebra de linha, e ainda dá sentido especial a aspas, apóstrofos e barras invertidas. Um nome como `copo d'água.jpg` para tudo com `unterminated quote`. Um nome com espaço vira vários argumentos, e o comando procura arquivos que não existem:

```bash,falha,erro:No such file or directory
#| mkdir -p fotos/2025 fotos/2026/natal fotos/lixo
#| touch fotos/2025/praia.jpg fotos/2025/IMG_0042.JPG 'fotos/2026/festa de ano.jpg' fotos/2026/natal/arvore.png fotos/2026/natal/ceia.jpeg fotos/lixo/a.tmp fotos/lixo/b.tmp fotos/leia-me.txt
#| touch -t 202501150900 fotos/2025/praia.jpg fotos/2025/IMG_0042.JPG
#| head -c 30000 /dev/zero > fotos/2026/video.mov
find fotos -name '*.jpg' | xargs ls
```

A saída é separar os nomes por um caractere que nenhum nome de arquivo pode ter, o byte nulo. `-print0` faz o `find` terminar cada caminho com ele, e `-0` faz o `xargs` separar só por ele. Os dois andam juntos:

```bash
#| mkdir -p fotos/2025 fotos/2026/natal fotos/lixo
#| touch fotos/2025/praia.jpg fotos/2025/IMG_0042.JPG 'fotos/2026/festa de ano.jpg' fotos/2026/natal/arvore.png fotos/2026/natal/ceia.jpeg fotos/lixo/a.tmp fotos/lixo/b.tmp fotos/leia-me.txt
#| touch -t 202501150900 fotos/2025/praia.jpg fotos/2025/IMG_0042.JPG
#| head -c 30000 /dev/zero > fotos/2026/video.mov
find fotos -name '*.jpg' -print0 | xargs -0 ls
```

Quando a lista vem vazia, o `xargs` do macOS não chama o comando, e o do Linux (GNU) chama uma vez, sem argumento nenhum. Num script que roda nos dois, `xargs -r` pede o comportamento do macOS.

`-n 2` passa no máximo dois argumentos por chamada. `-I {}` chama o comando uma vez por linha, com `{}` trocado pela linha inteira, em qualquer posição. `-J %`, que só existe no BSD, põe todos os argumentos de uma vez no lugar do `%`, útil quando eles não vão no fim, como no `mv`. `-P 4` roda até quatro chamadas ao mesmo tempo:

```bash
#| mkdir -p fotos/2025 fotos/2026/natal fotos/lixo
#| touch fotos/2025/praia.jpg fotos/2025/IMG_0042.JPG 'fotos/2026/festa de ano.jpg' fotos/2026/natal/arvore.png fotos/2026/natal/ceia.jpeg fotos/lixo/a.tmp fotos/lixo/b.tmp fotos/leia-me.txt
#| touch -t 202501150900 fotos/2025/praia.jpg fotos/2025/IMG_0042.JPG
#| head -c 30000 /dev/zero > fotos/2026/video.mov
echo a b c d e | xargs -n 2 echo
find fotos -name '*.tmp' | sort | xargs -I {} echo cp {} {}.bak
find fotos -name '*.tmp' | sort | xargs -J % echo mv % fotos/2026
```

## Um laço para cada arquivo

Quando cada arquivo pede mais de um comando, ou uma expansão do shell, o caminho é um laço. Para ler a saída do `-print0`, o `read` precisa de `-d ''`, que o faz parar no byte nulo em vez da quebra de linha, além do `IFS=` e do `-r` do capítulo de laços. Aqui, cada `.jpeg` vira `.jpg`, com o `${f%.jpeg}` do capítulo de expansões tirando a extensão velha:

```bash
#| mkdir -p fotos/2025 fotos/2026/natal fotos/lixo
#| touch fotos/2025/praia.jpg fotos/2025/IMG_0042.JPG 'fotos/2026/festa de ano.jpg' fotos/2026/natal/arvore.png fotos/2026/natal/ceia.jpeg fotos/lixo/a.tmp fotos/lixo/b.tmp fotos/leia-me.txt
#| touch -t 202501150900 fotos/2025/praia.jpg fotos/2025/IMG_0042.JPG
#| head -c 30000 /dev/zero > fotos/2026/video.mov
find fotos -name '*.jpeg' -print0 | while IFS= read -r -d '' f; do
  mv "$f" "${f%.jpeg}.jpg"
done
find fotos -name '*.jp*g' | sort
```

O `while` depois de um `|` roda num subshell, e as variáveis que ele mudar somem quando o laço acaba. Para contar ou acumular, dê a saída do `find` ao laço com `< <(...)`, a substituição de processo, e o laço roda no shell atual:

```bash
#| mkdir -p fotos/2025 fotos/2026/natal fotos/lixo
#| touch fotos/2025/praia.jpg fotos/2025/IMG_0042.JPG 'fotos/2026/festa de ano.jpg' fotos/2026/natal/arvore.png fotos/2026/natal/ceia.jpeg fotos/lixo/a.tmp fotos/lixo/b.tmp fotos/leia-me.txt
#| touch -t 202501150900 fotos/2025/praia.jpg fotos/2025/IMG_0042.JPG
#| head -c 30000 /dev/zero > fotos/2026/video.mov
n=0
while IFS= read -r -d '' f; do
  n=$((n + 1))
done < <(find fotos -type f -print0)
echo "$n arquivos"
```

Nunca escreva `for f in $(find ...)`: o resultado do `$( )` é quebrado nos espaços, e `festa de ano.jpg` vira três nomes.

## Cola

```text
find pasta                          tudo, recursivamente
-name '*.jpg'  -iname '*.jpg'       pelo nome (glob entre aspas)
-type f  -type d                    arquivos, pastas
-size +10k  -size -1024k            maior que 10 KiB, menor que 1 MiB
-mtime +30  -mtime -1               há 31 dias ou mais, últimas 24 horas
-newer arq                          modificado depois de arq
-maxdepth n  -mindepth n            profundidade (logo após a pasta)
a b                                 os dois (e)
a -o b                              um ou outro (ou)
! a                                 negação
\( a -o b \)                        agrupar
-path '*/x/*'                       pelo caminho inteiro
-path p -prune -o ... -print        pula a pasta p
-exec cmd {} \;                     uma chamada por arquivo
-exec cmd {} +                      uma chamada para vários
-delete                             apaga (sempre no fim)
-print0 | xargs -0 cmd              nomes com espaço, sem susto
xargs -n 2  -I {}  -J %  -P 4       por vez, por linha, no meio, paralelo
while IFS= read -r -d '' f          laço seguro sobre find -print0
done < <(find ... -print0)          o laço no shell atual
```
