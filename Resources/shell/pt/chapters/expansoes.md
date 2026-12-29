## Tamanho e pedaços

Antes de rodar um comando, o bash troca cada `$nome` pelo valor. Com chaves, ele pode fazer mais do que trocar: medir o valor, cortar um pedaço, substituir um trecho. Tudo isso acontece dentro do próprio bash, sem chamar outro programa, e por isso é rápido mesmo dentro de um laço.

`${#nome}` é o tamanho do valor, em caracteres. `${nome:início:tamanho}` é um pedaço dele, contando do zero:

```bash
data=2026-11-02
echo "${#data} caracteres"
echo "ano: ${data:0:4}"
echo "mês: ${data:5:2}"
echo "dia: ${data: -2}"
```

Sem o tamanho, o pedaço vai até o fim. Um início negativo conta a partir do fim, e o espaço antes do `-` é obrigatório: `${data:-2}`, colado, é o valor padrão do capítulo de argumentos, e daria a data inteira.

## Cortar o começo e o fim

Quatro formas cortam um padrão das pontas do valor. `#` corta do começo e `%` corta do fim; com um símbolo só, o corte é o menor que casa, e com dois, o maior. O padrão é o mesmo dos nomes de arquivo: `*` casa com qualquer coisa.

O uso mais comum é separar as partes de um caminho:

```bash
caminho=relatorios/2026/vendas.final.csv
echo "arquivo: ${caminho##*/}"
echo "pasta:   ${caminho%/*}"
```

`${caminho##*/}` tira o maior pedaço que termina numa `/`, e sobra o nome do arquivo. `${caminho%/*}` tira o menor pedaço que começa numa `/`, e sobra a pasta. Fazem o mesmo que os comandos `basename` e `dirname`, sem criar um processo para cada caminho: mil vezes, são 5 milésimos de segundo contra 1,4 segundo. A resposta muda quando não há barra nenhuma: com `notas.txt`, o `dirname` responde `.`, a pasta atual, e `${caminho%/*}` devolve `notas.txt` inteiro, porque não achou o que tirar.

Com o nome em mãos, a diferença entre um símbolo e dois aparece quando há mais de um ponto:

```bash
nome=vendas.final.csv
echo "${nome%.*}"
echo "${nome%%.*}"
echo "${nome#*.}"
echo "${nome##*.}"
```

Para a extensão, `${nome##*.}`; para o nome sem a extensão, `${nome%.*}`, com um `%` só, para não perder o `.final`. Um jeito de lembrar qual é qual: no teclado americano, o `#` fica antes do `$` e o `%` depois, como o começo e o fim.

```figure trim-ends
O # corta do começo, o % corta do fim; um símbolo tira o mínimo, dois tiram o máximo.
```

Quando o padrão não casa com nada, nada é cortado e o valor volta inteiro. Isso estraga a receita da extensão: num arquivo sem ponto, como `LEIAME`, `${nome##*.}` responde `LEIAME`, e o script acha que a extensão é essa. Quando pode haver nomes assim, pergunte antes se há um ponto:

```bash
for nome in vendas.csv LEIAME; do
  case $nome in
    *.*) echo "$nome: extensão ${nome##*.}" ;;
    *)   echo "$nome: sem extensão" ;;
  esac
done
```

É assim que se troca a extensão de vários arquivos de uma vez:

```bash
mkdir textos && cd textos && touch capitulo1.txt capitulo2.txt "leia me.txt"
for arquivo in *.txt; do
  mv "$arquivo" "${arquivo%.txt}.md"
done
ls
```

O `mv` não avisa quando o nome novo já existe: ele passa por cima, e o arquivo antigo some. Num script de verdade, teste antes com `[ -e "$novo" ]`. E, se um nome pode começar com hífen, escreva `mv -- "$arquivo" "$novo"`: o `--` diz que acabaram as opções, e o que vem depois é nome de arquivo.

## Trocar um trecho

`${nome/de/para}` troca a primeira ocorrência de um padrão; com duas barras no começo, `${nome//de/para}`, troca todas. Sem o `para`, o trecho é apagado:

```bash
frase="o rato roeu a roupa do rei"
echo "${frase/r/R}"
echo "${frase//r/R}"
echo "${frase// /}"
data=2026-11-02
echo "${data//-//}"
```

O padrão aceita `*`, `?` e colchetes, como os outros. Para trocar só no começo ou só no fim do valor, ponha `#` ou `%` logo depois da primeira barra: `${arquivo/#./_}` troca o ponto só quando ele é o primeiro caractere.

No bash 4 em diante, `${nome^^}` passa o valor para maiúsculas e `${nome,,}` para minúsculas. No bash 3.2 do macOS, as duas formas dão `bad substitution`: o bash escreve o erro, larga o comando em que elas estão, com o laço ou a função em volta, e **segue na linha de baixo**. O script pode chegar ao fim com o código 0 e o trabalho por fazer; só com `set -e` ele para ali. O `tr` faz o mesmo em qualquer versão, e as classes `[:lower:]` e `[:upper:]` cuidam dos acentos:

```bash
nome="joão da silva"
echo "$nome" | tr '[:lower:]' '[:upper:]'
```

## Valores padrão

O capítulo de argumentos mostrou `${1:-padrão}`. Ele é um de quatro irmãos, todos com os dois-pontos, que olham se a variável está vazia ou não existe:

```bash
unset nome
echo "1: ${nome:-anônimo}"
echo "2: [$nome]"
echo "3: ${nome:=visitante}"
echo "4: [$nome]"
echo "5: ${nome:+(tem nome)}"
```

`:-` só usa o padrão naquele lugar, e a variável continua vazia. `:=` usa e também guarda o padrão na variável. `:+` faz o contrário dos dois: dá o texto alternativo quando a variável **tem** valor, e nada quando está vazia, o que serve para acrescentar algo só quando faz sentido, como uma vírgula antes do segundo item de uma lista.

O quarto, `:?`, desiste: se a variável estiver vazia, o bash escreve a mensagem na saída de erro e encerra o script.

```bash,falha
arquivo=
echo "processando ${arquivo:?faltou o nome do arquivo}"
echo "esta linha não roda"
```

## Chaves

As chaves geram texto, sem olhar arquivo nenhum. Uma lista separada por vírgulas vira uma palavra para cada item, com o que estiver colado antes e depois; dois valores com `..` no meio viram uma sequência:

```bash
echo {norte,sul,leste}.csv
echo foto{1..4}.jpg
echo {a..e}
mkdir -p projeto/{src,docs,testes}
ls projeto
```

Um uso comum é a cópia de segurança: `cp config.txt{,.bak}` vira `cp config.txt config.txt.bak`. As chaves são expandidas antes das variáveis, e por isso `{1..$n}` não funciona: o bash não reconhece a sequência e deixa o texto como está. Para contar até uma variável, use o `for (( ))` ou o `seq` do capítulo de laços.

No bash 4, `{01..10}` completa com zeros e `{0..10..2}` conta de 2 em 2. O bash 3.2 não faz nenhuma das duas coisas:

```bash
echo {01..05}
printf 'foto%02d.jpg\n' {1..3}
```

Para os zeros, o `printf` com `%02d` funciona em todas as versões; para o passo, `seq 0 2 10`.

## Globs

Os padrões de nome de arquivo, que você já usou no `for`, têm três peças. `*` casa com qualquer sequência de caracteres, inclusive nenhuma. `?` casa com exatamente um caractere. `[abc]` casa com um caractere da lista, `[a-z]` com um do intervalo, e `[!abc]` com qualquer um que não esteja nela. O intervalo segue a ordem do idioma, e no bash do macOS `[a-z]` também pega quase todas as maiúsculas; para só minúsculas, use `[[:lower:]]`.

```bash
mkdir fotos && cd fotos && touch a1.jpg a2.jpg b1.jpg b10.jpg c1.png .oculta.jpg
echo *.jpg
echo ?1.*
echo [ab]1.jpg
echo [!a]*
echo .*.jpg
```

Os arquivos que começam com ponto ficam de fora do `*`; para pegar esses, o ponto precisa estar escrito no padrão. E quem expande o glob é o shell, antes de o comando rodar: o `echo` recebeu os nomes prontos, já em ordem alfabética.

```figure glob-match
O padrão contra os nomes da pasta. Quem casa vira argumento, em ordem alfabética, antes de o comando rodar.
```

Um glob nunca atravessa uma `/`. `*.txt` olha só a pasta atual, e `*/*.txt` olha as pastas que estão nela, um nível abaixo. O `**`, que desce por todos os níveis, só existe do bash 4 em diante, com `shopt -s globstar`; no 3.2, quem desce é o `find`, que tem um capítulo só dele.

Duas opções mudam o que os padrões alcançam. Com `shopt -s dotglob`, o `*` pega também os arquivos que começam com ponto. Com `shopt -s extglob`, o bash aceita padrões novos, e o mais útil é `!(padrão)`, que casa com tudo **menos** aquilo:

```console
$ ls
notas.bak  notas.txt  plano.txt
$ shopt -s extglob
$ echo !(*.bak)
notas.txt plano.txt
```

O `shopt` precisa estar numa linha antes da que usa o padrão. O bash lê uma linha inteira antes de rodar qualquer parte dela, e sem a opção ligada o `!(` é erro de sintaxe. Por isso este exemplo é para o Terminal, num bash: o app confere a sintaxe do script todo antes de rodar a primeira linha, e o recusa.

> Um glob não é uma expressão regular, embora use os mesmos símbolos. Aqui `*` quer dizer "qualquer texto" e `?`, "um caractere". Numa expressão regular os dois falam do que veio **antes** deles: "repetido" e "opcional". O `*.txt` do glob seria `.*\.txt` lá.

Quando nada casa, o padrão fica como está, com o `*` dentro, e o comando recebe esse texto. O `ls` então procura um arquivo chamado `*.txt`:

```bash,erro:No such file or directory
mkdir vazia && cd vazia
echo *.txt
ls *.txt
shopt -s nullglob
echo "com nullglob: [" *.txt "]"
```

Com `shopt -s nullglob`, o padrão sem resultado some. Cuidado com ele ligado: `ls *.txt` numa pasta sem `.txt` vira só `ls`, que lista tudo.

## A ordem das expansões

O bash não troca tudo de uma vez. Depois de cortar a linha em palavras, ele passa por cinco fases, sempre na mesma ordem, e cada uma trabalha com o que a anterior deixou:

1. **Chaves.** `{a,b}` e `{1..3}` viram várias palavras.
2. **Til, variáveis, `$( )` e contas**, da esquerda para a direita.
3. **Divisão em palavras**, só no que saiu da fase 2 e está fora das aspas.
4. **Nomes de arquivo.** Cada palavra com `*`, `?` ou `[` fora das aspas vira os nomes que casam.
5. **As aspas somem**, e o comando recebe a lista.

```figure expansion-order
Uma linha passando pelas cinco fases, até virar a lista de argumentos. Troque a linha para ver o que a ordem explica.
```

Só três fases mudam o **número** de palavras: as chaves, a divisão e os nomes de arquivo. Trocar uma variável pelo valor não muda. `$opcoes` guarda duas opções, e no fim da fase 2 ainda é uma palavra só, que a fase 3 parte. A exceção é o `"$@"`, que vira uma palavra para cada argumento mesmo dentro das aspas, e o `"${lista[@]}"` do capítulo de arrays, que faz o mesmo.

A ordem explica casos que parecem capricho do bash:

```bash
#| mkdir ordem && cd ordem && touch a.txt b.txt
n=2
padrao='*.txt'
lista='{1,2}'
echo {1..$n}
echo $padrao
echo $lista
echo $n{a,b} fim
echo ${n}{a,b}
```

`{1..$n}` passa pelas chaves quando o `$n` ainda é um `$n`, e ali não há sequência nenhuma. `$padrao` lista os arquivos, porque a fase dos nomes vem depois da das variáveis. `$lista` fica como está, porque a fase das chaves já tinha passado quando elas apareceram. E `$n{a,b}` some: as chaves geram `$na` e `$nb`, duas variáveis que não existem. Com `${n}{a,b}`, o nome termina onde você quer.

O til segue a mesma lógica. `~` vira a sua pasta pessoal, e `~ana` a pasta de `ana`, mas só no começo da palavra, fora das aspas e escrito por você. `"~/notas"`, entre aspas, procura uma pasta chamada `~`, e um til que veio de dentro de uma variável também fica como está. Nos scripts, prefira `"$HOME/notas"`, que funciona entre aspas.

O `eval` pega uma linha já pronta e a manda de volta para o começo, por todas as fases outra vez. Parece o remédio para o `{1..$n}`, e é uma porta aberta: se um pedaço da linha veio de fora, de um nome de arquivo ou de um argumento, o que houver nele roda como comando. Use um laço.
