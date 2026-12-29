## Como montar um pipeline

Cada guia mostrou uma ferramenta. Aqui elas trabalham juntas: cada seção é uma pergunta real sobre os arquivos do curso, respondida com um pipeline. Nenhum deles se escreve de uma vez. O caminho começa pela resposta, e não pelo comando: decida o que é **uma linha** do resultado, um IP, uma hora, uma região, e faça cada etapa levar o dado para mais perto disso.

A pergunta deste exemplo é que IPs mais recebem erros do site, com código 400 ou maior. Uma linha do resultado é um IP e uma contagem. O primeiro passo é filtrar, para o resto trabalhar com menos linhas. O `head` no fim serve só para conferir, e sai no passo seguinte:

```bash
awk '$9 >= 400' access.log | head -3
```

São 10 linhas de 40. Agora jogue fora o que não decide nada e fique com a coluna da resposta. O mesmo `awk` que filtra já escolhe o campo:

```bash
awk '$9 >= 400 { print $1 }' access.log | head -3
```

Saiu uma linha por erro, e a resposta pede uma linha por IP. Para o `uniq -c` contar, os iguais precisam ser vizinhos, e é só aqui que o `sort` entra. Ordenar cedo custa caro à toa, porque ele lê a entrada inteira antes de soltar a primeira linha:

```bash
awk '$9 >= 400 { print $1 }' access.log | sort | uniq -c
```

A resposta já está na tela, fora de ordem. Antes de seguir, confira a conta: 1 + 2 + 2 + 1 + 4 são 10, as mesmas 10 linhas que o filtro deixou passar. O último passo ordena pela contagem e corta:

```bash
awk '$9 >= 400 { print $1 }' access.log | sort | uniq -c | sort -rn | head -3
```

Rode a cada `|` antes de acrescentar o próximo. Um erro na segunda etapa ainda dá um resultado com cara de certo na quinta, e aí é bem mais difícil achar onde ele entrou. O botão **Etapas** faz isso nos exemplos: mostra quantas linhas entraram e saíram de cada comando e risca as que ficaram para trás. Use em todas as receitas daqui para baixo.

## Os cinco IPs que mais acessam

A primeira pergunta é quem mais acessa o site. O `cut` fica com o IP, o primeiro `sort` junta os iguais, o `uniq -c` conta cada grupo, o `sort -rn` põe as maiores contagens em cima e o `head` corta nas cinco primeiras:

```bash
cut -d' ' -f1 access.log | sort | uniq -c | sort -rn | head -5
```

## Os códigos de status por hora

A data do log de acesso tem a forma `[12/Dec/2026:10:01:15`, e a hora está nas posições 14 e 15. O `substr` do `awk` recorta a hora, o `$9` é o código, e o `sort | uniq -c` conta cada par:

```bash
awk '{ print substr($4, 14, 2) "h", $9 }' access.log | sort | uniq -c
```

Este log cobre uma hora só. Para faixas de dez minutos, troque o recorte por `substr($4, 14, 4) "0"`, que pega `10:0`, `10:1`... e completa com um zero.

## As páginas que dão 404

O `awk` filtra pelo código e imprime só o caminho, o `sort | uniq -c` conta e o `sort -rn` põe as mais pedidas primeiro. São os links quebrados que mais incomodam:

```bash
awk '$9 == 404 { print $7 }' access.log | sort | uniq -c | sort -rn
```

## O total de vendas por região, formatado

O `awk` pula o cabeçalho, soma quantidade vezes preço no array de cada região e imprime com o `printf`, região à esquerda e total com duas casas à direita. O `sort -k2,2nr` ordena pelo total, do maior para o menor:

```bash
awk -F, 'NR > 1 { t[$2] += $4 * $5 } END { for (r in t) printf "%-14s %9.2f\n", r, t[r] }' vendas.csv | sort -k2,2nr
```

## A venda de maior valor

O valor de uma venda não está em coluna nenhuma: é quantidade vezes preço. O `awk` calcula e põe o valor na frente da linha, o `sort -rn` ordena por ele, e o `head -1` fica com a maior:

```bash
awk -F, 'NR > 1 { printf "%.2f %s\n", $4 * $5, $0 }' vendas.csv | sort -rn | head -1
```

Pôr a chave de ordenação na frente, ordenar e depois tirar a chave é um truque que serve para qualquer critério que precise de conta.

## Os usuários que usam bash

O shell é o último campo do arquivo de usuários. O `grep` com `$` exige que a linha termine em `:/bin/bash`, o que deixa de fora um `/bin/bash5` imaginário, e o `cut` fica com o login:

```bash
grep ':/bin/bash$' usuarios.txt | cut -d: -f1
```

## Chaves repetidas num arquivo de configuração

Quando a mesma chave aparece duas vezes, só uma vale, e qual delas depende do programa. A cópia do exemplo ganha uma segunda `porta` no fim. O `grep -v` tira os comentários, o `sed` apaga as linhas vazias e tudo a partir do `=`, e o `sort | uniq -d` mostra só as chaves que aparecem mais de uma vez:

```bash
cp servidor.conf copia.conf
echo 'porta = 9090' >> copia.conf
grep -v '^#' copia.conf | sed '/^$/d; s/ *=.*//' | sort | uniq -d
```

## As palavras mais frequentes

O primeiro `tr` troca tudo o que não é letra por uma quebra de linha, e o `-s` junta as quebras seguidas: sai uma palavra por linha. O segundo põe tudo em minúsculas, para `Minha` e `minha` contarem juntas. O resto é a receita de contar de sempre:

```bash
tr -cs '[:alpha:]' '\n' < poema.txt | tr '[:upper:]' '[:lower:]' | sort | uniq -c | sort -rn | head -5
```

## Juntar dois arquivos pela chave

O `gerentes.csv`, criado no exemplo, diz quem cuida de cada região. O `awk` soma as unidades vendidas por região, o `sort` deixa a saída na ordem que o `join` exige, e o `join -t,` junta as linhas das duas fontes que têm a mesma região. O `-` no lugar do primeiro arquivo é a entrada padrão:

```bash
printf 'Centro-Oeste,Paula\nNordeste,Rui\nNorte,Iara\nSudeste,Marcos\nSul,Helena\n' > gerentes.csv
awk -F, 'NR > 1 { q[$2] += $4 } END { for (r in q) print r "," q[r] }' vendas.csv | sort | join -t, - gerentes.csv
```

## Um CSV a partir do log

Uma planilha abre CSV, e não log. O `BEGIN` escreve o cabeçalho, o `sub` tira a aspa que vem colada no método (`"GET`), e o `print` junta os campos com vírgulas. O `head` só encurta a saída aqui; sem ele, o CSV sai inteiro, pronto para um `> acessos.csv`:

```bash
awk 'BEGIN { print "ip,metodo,caminho,status" } { sub(/^"/, "", $6); print $1 "," $6 "," $7 "," $9 }' access.log | head -4
```

## Linhas repetidas

`sort | uniq -d` imprime uma vez cada linha que aparece mais de uma vez. Para só saber se há alguma, o `grep -q .` responde com o código de saída, e o `if` decide. Na segunda parte, a pergunta é sobre um pedaço da linha: que IPs pediram a mesma página mais de uma vez. O `awk` fica com o IP e o caminho, e o resto encontra os pares repetidos:

```bash
if sort vendas.csv | uniq -d | grep -q .; then
  echo "vendas.csv tem linhas repetidas"
else
  echo "vendas.csv não tem linhas repetidas"
fi
awk '{ print $1, $7 }' access.log | sort | uniq -d | head -3
```

## Um relatório em uma linha

Para uma mensagem de chat, um título de janela ou uma linha de log, às vezes o resumo precisa caber numa linha só. O `awk` pega o nível, o `sort | uniq -c` conta, o segundo `awk` escreve cada par como `NIVEL=n`, e o `paste -sd' ' -` junta todas as linhas numa, separadas por espaço:

```bash
awk '{ print $3 }' app.log | sort | uniq -c | awk '{ print $2 "=" $1 }' | paste -sd' ' -
```

## Cola

```cola
cut | sort | uniq -c | sort -rn | head     os N mais frequentes
awk '{ print substr($4, 14, 2) }'          um pedaço de um campo
awk '$9 == 404 { print $7 }'               filtrar e escolher a coluna
awk '{ t[$1] += $2 } END { ... }' | sort   somar por grupo
awk '{ print chave, $0 }' | sort | head    ordenar por um valor calculado
grep 'fim$' | cut -d: -f1                  filtrar pelo fim e pegar o campo
sed 's/ *=.*//' | sort | uniq -d           chaves repetidas
tr -cs '[:alpha:]' '\n'                    uma palavra por linha
sort | join -t, - outro.csv                juntar pela chave
awk 'BEGIN { print "cab" } { ... }'        gerar CSV com cabeçalho
sort | uniq -d | grep -q .                 há linhas repetidas?
... | paste -sd' ' -                       tudo numa linha
```
