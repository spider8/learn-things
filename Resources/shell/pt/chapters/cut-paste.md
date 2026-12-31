## Campos: cut -d e -f

O `cut` corta cada linha em pedaços e imprime só os que você pedir. `-d` diz qual caractere separa os campos, e `-f`, quais campos sair. Sem `-d`, o separador é o tab. A região de cada venda é o campo 2 do CSV:

```bash
cut -d, -f2 sales.csv | head -4
```

`-f` aceita listas e faixas: `-f1,3` são os campos 1 e 3, `-f2-4` do 2 ao 4, `-f3-` do 3 até o fim. Nos usuários, o separador é `:` e o login e o shell são o primeiro e o último campo:

```bash
cut -d, -f1,3 sales.csv | head -3
cut -d, -f2-4 sales.csv | head -3
cut -d: -f1,6 users.txt | head -3
```

Os campos saem sempre na ordem do arquivo, não na ordem em que você pediu. `-f3,1` é o mesmo que `-f1,3`. Para trocar colunas de lugar, o `awk` é que resolve, como no guia dele.

```bash
cut -d, -f3,1 sales.csv | head -3
```

O `cut` não conhece as aspas do CSV: em `"Lima, Ana",30`, a vírgula de dentro das aspas também separa, e os campos seguintes andam uma posição. O `awk -F,` e o `read` com `IFS=,` têm o mesmo limite. Eles servem para arquivos simples, como os deste curso; para um CSV com aspas, use um programa que leia CSV de verdade.

Uma linha sem o separador sai inteira, como se fosse um campo só. Num arquivo de configuração, os comentários e as linhas vazias passam direto. `-s` descarta as linhas que não têm o separador:

```bash
cut -d= -f2 server.conf | head -5
echo "----------"
cut -s -d= -f2 server.conf
```

O espaço que sobrou antes de cada valor veio do arquivo, que usa ` = ` com espaços. O `cut` não apara nada: ele corta exatamente no caractere que você deu.

## Caracteres: cut -c

Quando o dado está sempre na mesma posição, como a data e a hora no começo de cada linha do `app.log`, dá para cortar por posição. `-c12-13` são o 12º e o 13º caracteres, a hora. Juntando com o `sort | uniq -c` do próximo guia, sai quantas linhas o log tem por hora:

```bash
cut -c12-13 app.log | sort | uniq -c
```

No macOS, com o idioma em UTF-8, o `-c` conta letras, e uma letra acentuada vale uma. O `cut` do GNU, no Linux, conta bytes no `-c`, e um `ã` vale dois: as linhas com acento saem mais curtas, às vezes com uma letra partida ao meio.

```bash
cut -c1-12 poem.txt | head -4
```

## Separadores repetidos

Para o `cut`, cada separador marca um campo, inclusive quando há dois seguidos: entre eles fica um campo vazio. No `access.log` os campos são separados por um espaço só, e o `cut -d' '` funciona bem. Já a saída do `uniq -c` alinha os números com espaços à esquerda, e aí o `cut` se perde:

```bash
tail -n +2 sales.csv | cut -d, -f2 | sort | uniq -c > regions.txt
cut -d' ' -f2 regions.txt
```

Saíram linhas vazias: antes do `3` há três espaços, e o campo 2 é o vazio entre o primeiro e o segundo. O `tr -s ' '` espreme cada sequência de espaços em um só. Sobra um espaço no começo, então o nome da região é o campo 3:

```bash
#| tail -n +2 sales.csv | cut -d, -f2 | sort | uniq -c > regions.txt
tr -s ' ' < regions.txt | cut -d' ' -f3
```

O `awk` faz isso sem conta nenhuma, porque ele separa os campos por qualquer sequência de espaços e ignora os do começo: `awk '{print $2}' regions.txt`. Para colunas alinhadas com espaços, ele é a ferramenta certa. A largura que o `uniq -c` usa também muda entre sistemas (o do GNU alinha em 7 colunas, o do macOS em 4), mais um motivo para não contar espaços.

```figure cut-fields
Para o cut, dois espaços seguidos têm um campo vazio no meio. O awk trata a sequência toda como um separador só. Mude o jeito de separar, o campo e a linha.
```

## Lado a lado: paste

O `paste` faz o contrário do `cut`: junta a linha 1 de cada arquivo numa linha só, depois a linha 2, e assim por diante, com um tab no meio. `-d` troca o tab por outro separador:

```bash
cut -d: -f1 users.txt > logins.txt
cut -d: -f6 users.txt > shells.txt
paste -d' ' logins.txt shells.txt | head -4
```

Com a substituição de processo do capítulo de redirecionamento, nem é preciso criar os arquivos: `paste -d' ' <(cut -d: -f1 users.txt) <(cut -d: -f6 users.txt)` dá o mesmo resultado.

## Várias linhas numa só: paste -s

`-s` muda o sentido: em vez de juntar arquivos lado a lado, ele junta todas as linhas de um arquivo numa só. O `-` no lugar do nome quer dizer "a entrada padrão". É o jeito clássico de transformar uma coluna em lista:

```bash
cut -d: -f1 users.txt | paste -s -d, -
```

Com `+` como separador, a lista vira uma conta, e o `bc`, a calculadora da linha de comando, resolve. Aqui, o total de itens vendidos:

```bash
tail -n +2 sales.csv | cut -d, -f4 | paste -s -d+ - | bc
```

Cada `-` também conta como um arquivo, e todos leem da mesma entrada. Com `paste - - -`, o primeiro pega a linha 1, o segundo a 2, o terceiro a 3, e o ciclo recomeça: as linhas saem de três em três.

```bash
cut -d: -f1 users.txt | paste - - -
```

## Um CSV alinhado: column -t

Para ler um CSV na tela, `column -t` alinha as colunas. `-s,` diz que o separador é a vírgula:

```bash
head -6 sales.csv | column -t -s,
```

O `column` do macOS junta separadores vizinhos: num campo vazio, como em `a,,c`, o resto da linha anda uma coluna para a esquerda. Serve para olhar, não para processar.

## Juntar pela chave: join

O `join` junta dois arquivos pela primeira coluna, como um `JOIN` de banco de dados: para cada chave que existe nos dois, ele imprime a chave, o resto da linha do primeiro e o resto da linha do segundo. Ele exige que os dois estejam **ordenados** pela chave, e sem isso as junções simplesmente não acontecem:

```bash
printf 'eva Natal\nana Recife\ncarla Belém\nbruno Manaus\n' > cities.txt
join grades.txt cities.txt
```

Só a `eva` saiu, sem nenhum aviso. O `grades.txt` está em ordem, mas o `cities.txt` não.

O `join` lê os dois arquivos ao mesmo tempo, com uma linha de cada na mão, e compara as duas chaves. Se são iguais, ele imprime e anda nos dois. Se não, ele descarta a menor e anda só naquele arquivo: em ordem, uma chave menor que a do outro lado já não tem como aparecer lá. Fora de ordem essa conta está errada, e a chave que ele descartou estava logo adiante.

```figure join-merge
O join anda com um ponteiro em cada lista e nunca volta. Fora de ordem, ele passa pelas chaves sem encontrá-las. Ligue o sort e compare.
```

É por isso que ele é barato: lê cada arquivo uma vez e guarda só as linhas que está comparando, por maiores que os dois sejam. O trabalho de verdade fica com o `sort` que vem antes. O `-` lê o segundo arquivo da entrada padrão. O `join` do GNU pelo menos avisa quando a entrada está fora de ordem; o do macOS fica quieto.

```bash
#| printf 'eva Natal\nana Recife\ncarla Belém\nbruno Manaus\n' > cities.txt
sort cities.txt | join grades.txt -
```

O `davi` e o `fabio` ficaram de fora porque não têm cidade. `-a 1` mantém as linhas do primeiro arquivo que não têm par, e `-v 1` mostra só elas. E quando uma chave se repete dos dois lados, saem todas as combinações: duas linhas de `ana` em cada arquivo dão quatro.

```bash
#| printf 'eva Natal\nana Recife\ncarla Belém\nbruno Manaus\n' > cities.txt
sort cities.txt | join -v 1 grades.txt -
```

`-t` escolhe o separador e `-o` escolhe as colunas da saída, no formato `file.field`. Aqui, o login, a pasta pessoal e o papel de cada pessoa da lista:

```bash
printf 'ana:admin\ncarla:dev\n' > roles.txt
join -t: -o 1.1,1.5,2.2 <(sort users.txt) roles.txt
```

## O último campo: rev

O `cut` conta campos a partir do começo. Quando o número de campos varia e você quer o último, como o nome do arquivo no fim de um caminho, inverta a linha com o `rev`, pegue o primeiro campo e inverta de volta. Veja nas **Etapas** o texto de trás para frente no meio do caminho:

```bash
cut -d: -f5 users.txt | rev | cut -d/ -f1 | rev
```

## Cola

```cola
cut -d, -f2           o campo 2, com vírgula separando
-f1,3  -f2-4  -f3-    lista, faixa, do 3 até o fim
-s                    descarta linhas sem o separador
cut -c1-10            caracteres de 1 a 10
tr -s ' ' | cut       para separadores repetidos
paste a b             junta linhas de a e b, com tab
paste -d' ' a b       com outro separador
paste -s -d, -        todas as linhas numa só
paste - - -           de três em três linhas
column -t -s,         mostra um CSV alinhado
join a b              junta pela coluna 1 (a e b ordenados)
join -t: -o 1.1,2.2   separador e colunas da saída
join -1 2 -2 1        chave no campo 2 de a e 1 de b
join -a 1  -v 1       também, ou só, as linhas de a sem par
rev | cut -f1 | rev   o último campo
```
