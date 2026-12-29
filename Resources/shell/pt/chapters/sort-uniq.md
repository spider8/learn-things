## sort: ordem de texto

O `sort` lê todas as linhas, ordena e imprime. Sem opção nenhuma, ele compara as linhas como texto, do primeiro caractere em diante, e `-r` inverte a ordem:

```bash
cut -d: -f1 usuarios.txt | sort | paste -s -d' ' -
cut -d: -f1 usuarios.txt | sort -r | paste -s -d' ' -
```

"Como texto" depende do idioma. Com o idioma em `en_US.UTF-8`, como aqui e na maioria dos Macs, maiúsculas e minúsculas ficam juntas e as letras com acento ficam perto das sem acento. Com `LC_ALL=C`, o `sort` compara os bytes: todas as maiúsculas vêm antes de todas as minúsculas, e o `é` vai para o fim. Scripts que precisam da mesma ordem em qualquer máquina costumam fixar `LC_ALL=C`:

```bash
printf 'eva\nAna\nbruno\nZé\nana\n' | sort | paste -s -d' ' -
printf 'eva\nAna\nbruno\nZé\nana\n' | LC_ALL=C sort | paste -s -d' ' -
```

## Números: -n e -h

Na ordem de texto, `10` vem antes de `9`, porque o `1` vem antes do `9`. `-n` compara o número do começo da linha, com sinal e casas decimais. O separador das casas é o do idioma do sistema: num Terminal em português, `1.5` não é lido como um e meio, e a ordem sai errada. `LC_ALL=C sort -n` resolve:

```bash
printf '10\n9\n100\n2\n' | sort | paste -s -d' ' -
printf '10\n9\n100\n2\n' | sort -n | paste -s -d' ' -
```

`-h` entende os tamanhos que o `du -h` e o `ls -lh` imprimem, com `K`, `M` e `G`. O `sort` do macOS e o do GNU têm o `-h`; sistemas mais antigos, não.

```bash
printf '2K\n512\n1M\n30K\n' | sort -h | paste -s -d' ' -
```

## Por coluna: -t e -k

`-k` escolhe a chave, a parte da linha que o `sort` compara, e `-t` diz o que separa os campos. Sem `-t`, os campos são separados por espaços. `-k4,4` é a chave que começa e termina no campo 4, e as letras depois dela valem só para essa chave: `-k4,4nr` é "o campo 4, como número, do maior para o menor". As três vendas com mais itens:

```bash
tail -n +2 vendas.csv | sort -t, -k4,4nr | head -3
```

O `,4` importa. `-k2` quer dizer "do campo 2 **até o fim da linha**", e uma chave assim engole tudo o que vem depois. Com duas chaves, região e depois quantidade, a diferença aparece:

```bash
tail -n +2 vendas.csv | sort -t, -k2,2 -k4,4nr | head -3
echo "----------"
tail -n +2 vendas.csv | sort -t, -k2 -k4,4nr | head -3
```

Na primeira, as vendas do Centro-Oeste saem da maior para a menor quantidade. Na segunda, a primeira chave vai da região até o preço, então duas vendas só empatam se forem iguais do campo 2 em diante, e a quantidade nunca é consultada: elas saíram em ordem de produto. Dê sempre o fim da chave.

```figure sort-keys
A parte pintada é o que o sort compara, e ao lado está quem decidiu cada vizinhança. Sem o ,2 a primeira chave vai até o fim da linha, e a segunda não chega a ser usada.
```

Sem o `-t` há outra armadilha: os espaços que vêm antes de um campo **fazem parte dele**. Numa saída alinhada em colunas, com espaços a mais em algumas linhas, a chave começa por esses espaços, e a linha que tem mais deles vem primeiro. A letra `b` na chave manda ignorá-los:

```bash
printf 'x  bruno\ny ana\n' | sort -k2,2
echo "----------"
printf 'x  bruno\ny ana\n' | sort -k2b,2
```

Com `n` isso não acontece, porque o número é lido depois dos espaços.

## Sem repetir e sem caixa: -u e -f

`-u` imprime cada linha uma vez só. As regiões do arquivo, sem o cabeçalho:

```bash
tail -n +2 vendas.csv | cut -d, -f2 | sort -u
```

`-f` ignora a diferença entre maiúsculas e minúsculas na comparação. Junto com `-u`, ele trata `Sul` e `sul` como a mesma linha e fica com uma delas:

```bash
printf 'Sul\nsul\nNorte\nSUL\n' | sort -u | paste -s -d' ' -
printf 'Sul\nsul\nNorte\nSUL\n' | sort -f -u | paste -s -d' ' -
```

Com `-k`, o `-u` olha só a chave: `sort -t, -k2,2 -u` deixa uma linha por região.

## Estável e conferido: -s e -c

Quando duas linhas empatam na chave, o `sort` desempata comparando as linhas inteiras. `-s` desliga esse desempate e deixa as linhas empatadas na ordem em que chegaram. É o que permite ordenar em duas passadas: primeiro pela quantidade, depois pela região, sem perder a ordem da primeira passada dentro de cada região:

```bash
tail -n +2 vendas.csv | sort -t, -k4,4nr | sort -t, -k2,2 -s | head -4
```

Sem o `-s`, a segunda passada desempataria pela linha inteira, que começa pela data, e a ordem por quantidade se perderia. Aqui daria para usar duas chaves num `sort` só; as passadas servem quando a ordem anterior vem de outro programa.

`-c` não ordena: confere se a entrada já está em ordem. Se estiver, ele não diz nada e termina com 0; se não, aponta a primeira linha fora do lugar e termina com 1.

```bash,falha,erro:disorder
sort -c notas.txt && echo "notas.txt está em ordem"
sort -c usuarios.txt
```

## uniq: só os vizinhos

O `uniq` junta linhas iguais **vizinhas** numa só. Ele não guarda o que já viu, então repetições separadas por outras linhas passam. Nas primeiras linhas do log, o `203.0.113.5` aparece duas vezes na saída, porque só duas das três ocorrências estavam coladas:

```bash
cut -d' ' -f1 access.log | head -6 | uniq
```

Por isso o `uniq` quase sempre vem depois de um `sort`, que põe as linhas iguais lado a lado:

```figure group-count
Para o uniq, só existe a linha anterior. É o sort que põe as iguais lado a lado. Ligue o sort e siga as mesmas oito linhas.
```

`-c` põe na frente de cada linha quantas vezes ela apareceu:

```bash
cut -d' ' -f1 access.log | sort | uniq -c
```

Os números saem alinhados à direita, com espaços na frente, e a largura muda entre sistemas: no macOS são 4 colunas, no GNU são 7. `-d` imprime só as linhas que se repetem, e `-u` só as que aparecem uma vez. O IP que acessou uma vez só, e os que voltaram:

```bash
cut -d' ' -f1 access.log | sort | uniq -u
echo "----------"
cut -d' ' -f1 access.log | sort | uniq -d
```

`-i` ignora maiúsculas na comparação, e a linha que fica é a primeira de cada grupo:

```bash
printf 'ERROR\nerror\nError\nWARN\n' | uniq -ic
```

## Os mais frequentes

Juntando os dois, sai a receita mais usada da linha de comando: `sort | uniq -c | sort -rn | head`. Ordenar para agrupar, contar cada grupo, ordenar pela contagem, do maior para o menor, e ficar com o topo. As páginas mais pedidas do site; clique em **Etapas** e veja cada passo:

```bash
cut -d' ' -f7 access.log | sort | uniq -c | sort -rn | head -5
```

O `sort` do meio tem um custo que os outros não têm. O `cut` e o `uniq` trabalham com uma linha de cada vez, mas o `sort` só pode imprimir a primeira linha depois de ler a última, porque a menor pode ser ela. Ele guarda tudo na memória, e o que não cabe vai para arquivos temporários. No Mac em que este curso foi escrito, com um arquivo de 3 milhões de linhas e só 7 valores diferentes, o `sort` ocupou 148 MB; o `awk '{ n[$1]++ }'` do guia de `awk`, que guarda uma conta por valor, ocupou 1,4 MB. Para arquivos comuns não faz diferença. Para um log que não para de crescer, faz.

Nos empates, o `sort -rn` desempata pela linha inteira, também invertida: `4 Sul` vem antes de `4 Nordeste`. Para desempatar em ordem alfabética, use duas chaves, a contagem numérica e invertida e depois o nome:

```bash
tail -n +2 vendas.csv | cut -d, -f2 | sort | uniq -c | sort -k1,1nr -k2,2
```

## Duas listas: comm

O `comm` compara duas listas **ordenadas** e imprime três colunas: o que só está na primeira, o que só está na segunda e o que está nas duas, separadas por tabs. Os IPs que fizeram `POST` e os que levaram um 404:

```bash
grep '"POST' access.log | cut -d' ' -f1 | sort -u > post.txt
grep ' 404 ' access.log | cut -d' ' -f1 | sort -u > erro404.txt
comm post.txt erro404.txt
```

As opções `-1`, `-2` e `-3` escondem a coluna de mesmo número. `-12` deixa só a terceira, o que está nas duas; `-23` deixa só a primeira, o que está só na primeira:

```bash
#| grep '"POST' access.log | cut -d' ' -f1 | sort -u > post.txt
#| grep ' 404 ' access.log | cut -d' ' -f1 | sort -u > erro404.txt
comm -12 post.txt erro404.txt
echo "----------"
comm -23 post.txt erro404.txt
```

```figure comm-columns
Cada linha cai em uma de três colunas. As opções -1, -2 e -3 escondem, não escolhem. Ponha e tire nomes das duas listas.
```

O `comm` percorre as duas listas uma vez só, lado a lado, e por isso exige que estejam em ordem. Fora de ordem, ele passa por um nome sem ver que está nas duas, e o põe na coluna errada sem avisar. O guia anterior mostra esse passo a passo no `join`, que anda do mesmo jeito.

## Cola

```cola
sort                               ordem de texto, conforme o idioma
LC_ALL=C sort                      ordem dos bytes, igual em toda máquina
-r                                 inverte
-n                                 número no começo da linha
-h                                 tamanhos com K, M, G
-t, -k2,2                          chave: só o campo 2, campos separados por vírgula
-k4,4nr                            campo 4, numérico, do maior para o menor
-k2b,2                             ignora os espaços antes do campo 2
-k2,2 -k4,4nr                      duas chaves: a segunda desempata a primeira
-u                                 uma linha de cada (com -k, uma por chave)
-f                                 ignora maiúsculas
-s                                 estável: empates na ordem de chegada
-c                                 só confere se está em ordem
uniq                               junta linhas iguais vizinhas
uniq -c                            com a contagem na frente
uniq -d  uniq -u                   só as repetidas / só as únicas
uniq -i                            ignora maiúsculas
sort | uniq -c | sort -rn | head   os N mais frequentes
comm a b                           só em a, só em b, nas duas (a e b ordenados)
comm -12  comm -23                 nas duas / só em a
```
