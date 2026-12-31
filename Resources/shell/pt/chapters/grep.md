## Uma linha por vez

O `grep` lê a entrada uma linha de cada vez e imprime as linhas que contêm o padrão. Só isso, e é por ser só isso que ele aparece em quase todo pipeline que mexe com texto. O primeiro argumento é o padrão; os outros, os arquivos. Sem arquivo, ele lê a entrada padrão.

```bash
grep ERROR app.log
```

O padrão é uma expressão regular, assunto do próximo guia. Por enquanto, pense nele como um texto a procurar, sempre entre aspas simples, para o shell não mexer em espaços, `*` ou `$`. Com espaços em volta, `' 500 '` acha o código de status e não um `500` perdido no meio de outro número.

Como o `grep` só filtra, ele também encaixa no meio de um pipeline. Na segunda linha, ele separa as requisições `POST`, e o `cut` (do guia de colunas) fica com o IP e o caminho:

```bash
grep ' 500 ' access.log
grep '"POST' access.log | cut -d' ' -f1,7
```

## Maiúsculas, o inverso e a contagem

`-i` ignora a diferença entre maiúsculas e minúsculas. `-v` inverte: imprime as linhas que **não** contêm o padrão. `-c` não imprime as linhas, só quantas são:

```bash
grep -c error app.log
grep -ci error app.log
grep -vc INFO app.log
```

O `-c` conta **linhas**, não ocorrências: uma linha com o padrão duas vezes conta uma. Ele também substitui o `grep ... | wc -l`, que no macOS ainda devolve o número com espaços na frente.

O `-v` brilha para limpar arquivos. Um arquivo de configuração sem os comentários e sem as linhas vazias sai com dois `grep -v` em sequência. `^` quer dizer "começo da linha" e `^$` é a linha vazia; o próximo guia explica os dois. Clique em **Etapas** para ver cada filtro tirando a sua parte:

```bash
grep -v '^#' server.conf | grep -v '^$'
```

## Onde e o quê: -n e -o

`-n` põe o número da linha na frente de cada resultado, o que ajuda a abrir o arquivo no lugar certo:

```bash
grep -n WARN app.log
```

`-o` imprime só o pedaço que casou, um por linha, em vez da linha inteira. É ele que transforma o `grep` em extrator de dados. `[a-z]*` quer dizer "letras minúsculas, quantas houver"; com ele, o `-o` tira o usuário de cada linha, e o resto do pipeline conta quantas linhas cada um tem:

```bash
grep -o 'user=[a-z]*' app.log | sort | uniq -c
```

Cada opção responde a uma pergunta diferente: `-i`, `-v` e `-w` mudam **quais** linhas são escolhidas; `-n`, `-o` e `-c` mudam **o que** sai delas. O código de saída só olha a primeira pergunta, se alguma linha foi escolhida:

```figure grep-options
Ligue as opções e veja o que muda: quais linhas saem, que pedaço delas, e o código no fim.
```

## A palavra inteira e a linha inteira

O padrão casa em qualquer lugar da linha, inclusive no meio de uma palavra. Procurar `Nossa` acha também `Nossas`. Com `-w`, o pedaço que casou precisa estar sozinho, com algo que não seja letra, número ou `_` dos dois lados:

```bash
grep -n 'Nossa' poem.txt
grep -nw 'Nossa' poem.txt
```

`-x` vai além e exige que a linha inteira seja o padrão. `port = 80` está dentro de `port = 8080`, mas não é a linha toda. Um padrão vazio com `-x` casa só com linhas vazias, um jeito curto de contá-las:

```bash
grep 'port = 80' server.conf
grep -x 'port = 80' server.conf || echo "nenhuma linha é exatamente isso"
grep -cx '' server.conf
```

## Vários padrões: -e e -f

Para procurar mais de um padrão de uma vez, dê um `-e` para cada. A linha sai se casar com qualquer um deles:

```bash
grep -e WARN -e ERROR app.log
```

Quando a lista é grande, ou vem de outro lugar, ela vai para um arquivo, um padrão por linha, e o `-f` lê o arquivo. Aqui, todas as linhas de dois usuários, com as linhas de cada nível contadas no fim. Veja nas **Etapas** o `cut` pegando a terceira coluna, o nível:

```bash
printf 'user=carla\nuser=davi\n' > suspects.txt
grep -f suspects.txt app.log | cut -d' ' -f3 | sort | uniq -c
```

## Texto fixo: -F

Num padrão, o ponto quer dizer "qualquer caractere", e o colchete abre uma lista de caracteres. Isso surpreende quando você procura um preço, um IP ou uma data. Procurar o preço `2.50` acha também o tamanho `2950` no log de acesso:

```bash
grep '2.50' sales.csv access.log
```

`-F` trata o padrão como texto fixo: nenhum caractere é especial. Com um colchete sem par, a diferença deixa de ser de resultado e vira erro, porque o `grep` não entende o padrão. O código de saída 2 avisa que algo deu errado, e não que nada foi achado:

```bash,falha,erro:brackets ([ ]) not balanced
grep -cF '[12/Dec/2026:10:1' access.log
grep -c '[12/Dec/2026:10:1' access.log
```

O IP `192.0.2.1` não aparece no log, mas o `grep` acha três linhas: ele está dentro de `192.0.2.14`. Para IPs, junte `-F`, que acaba com o ponto curinga, e `-w`, que exige o IP inteiro:

```bash
grep -c '192.0.2.1' access.log
grep -cwF '192.0.2.1' access.log
echo "código: $?"
```

Com `-cwF`, a contagem cai para 0 e o código de saída vira 1, o de "não achei". Esse código volta no fim do guia.

Ainda sobra um engano possível: um IP pode aparecer no meio do endereço pedido, como em `/bloquear?ip=192.0.2.14`, e essa linha é de outra pessoa. Quando importa a coluna, e não a linha, corte a coluna antes e compare a linha inteira que sobrou:

```bash
cut -d' ' -f1 access.log | grep -cxF '192.0.2.14'
```

## Contexto: -A, -B e -C

Uma linha de erro raramente conta a história toda. `-A n` mostra também as `n` linhas depois (*after*), `-B n` as de antes (*before*) e `-C n` as dos dois lados. Quando dois trechos não são vizinhos, o `grep` separa um do outro com uma linha `--`.

O `-B` responde à pergunta "o que aconteceu logo antes?". Na segunda parte do exemplo, as três linhas que vieram antes da queda do banco, com o último aviso de disco no meio:

```bash
grep -A1 ERROR app.log
echo "=========="
grep -B3 'connection lost' app.log
```

Cada linha achada abre a sua janela. Se duas janelas se encostam ou se sobrepõem, elas viram um trecho só, sem linha repetida e sem o `--`:

```figure context-window
A janela em volta de cada linha achada. Quando duas se encostam, o separador -- desaparece.
```

## Vários arquivos e pastas

Com mais de um arquivo, o `grep` põe o nome do arquivo na frente de cada resultado, inclusive no `-c`. `-h` tira o nome. `-l` imprime só os nomes dos arquivos que têm o padrão, e `-L`, os que não têm:

```bash
grep -c ERROR app.log access.log
grep -l ERROR app.log access.log grades.txt
grep -L ERROR app.log access.log grades.txt
```

`-r` desce pelas pastas. `--include` limita a busca aos arquivos cujo nome casa com o glob, e `-n` mostra a linha. A ordem em que o `grep` visita os arquivos depende do sistema, então o `sort` no fim deixa a saída sempre igual:

```bash
mkdir -p project/src project/docs
printf 'x=1\n# TODO: validar a entrada\n' > project/src/main.sh
printf '# TODO: testar com arquivo vazio\nexit 0\n' > project/src/util.sh
printf 'TODO: escrever o manual\n' > project/docs/guide.md
grep -rn --include='*.sh' TODO project | sort
```

Dê sempre a pasta ao `-r`. Sem ela, o `grep` procura na pasta atual, com tudo o que houver dentro; se é isso mesmo que você quer, escreva `.`, e quem lê o script não precisa adivinhar.

## O código de saída, -q e -m

O `grep` termina com 0 quando achou alguma linha, 1 quando não achou nenhuma e 2 quando deu erro (um arquivo que não existe, um padrão inválido). É por isso que ele funciona direto num `if`, como no capítulo de condicionais:

```bash,erro:No such file or directory
grep -c ERROR app.log; echo "código: $?"
grep -c DEBUG app.log; echo "código: $?"
grep -c ERROR missing.log; echo "código: $?"
```

Repare que o `-c` imprimiu `0` e mesmo assim terminou com 1. Num `if`, você quer só o código, sem as linhas na tela: é o trabalho do `-q`, que não imprime nada e para de ler na primeira linha que casa:

```bash
if grep -q 'connection lost' app.log; then
  echo "o banco caiu pelo menos uma vez"
fi
```

`-m n` para depois de `n` linhas encontradas. Em arquivos grandes, poupa tempo quando só a primeira ocorrência interessa:

```bash
grep -m1 -n ERROR app.log
```

## Cola

```cola
grep 'pattern' file   linhas que contêm o padrão
-i                    ignora maiúsculas e minúsculas
-v                    linhas que não contêm o padrão
-c                    só a quantidade de linhas
-n                    número da linha na frente
-o                    só o pedaço que casou, um por linha
-w                    o padrão como palavra inteira
-x                    o padrão como linha inteira
-e p1 -e p2           vários padrões (qualquer um serve)
-f list.txt           padrões de um arquivo, um por linha
-F                    texto fixo, sem caracteres especiais
-A n  -B n  -C n      n linhas depois / antes / dos dois lados
-h                    sem o nome do arquivo na frente
-l  -L                só os arquivos que têm / não têm o padrão
-r folder             busca nas pastas, recursivamente
--include='*.sh'      com -r, só arquivos que casam com o glob
-q                    nada na saída, só o código
-m n                  para depois de n linhas encontradas
$?                    0 achou, 1 não achou, 2 erro
```
