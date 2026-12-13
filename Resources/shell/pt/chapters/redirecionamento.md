## A saída para um arquivo

Todo programa começa com três canais abertos: a entrada padrão (o número 0), a saída padrão (1) e a saída de erro (2). No Terminal, a entrada vem do teclado e as duas saídas vão para a tela. Um redirecionamento muda para onde um canal aponta antes de o comando rodar, e o comando nem fica sabendo.

`>` manda a saída para um arquivo, criando o arquivo ou apagando o que ele tinha. `>>` acrescenta no fim:

```bash
echo "primeira" > saida.txt
echo "segunda" > saida.txt
cat saida.txt
echo "terceira" >> saida.txt
cat saida.txt
```

O `>` esvazia o arquivo antes de o comando começar, e por isso `sort dados.txt > dados.txt` não ordena nada: quando o `sort` abre o arquivo para ler, ele já está vazio. Grave num arquivo novo e renomeie depois.

`<` faz o contrário: a entrada do comando passa a vir de um arquivo. Muitos programas aceitam o nome do arquivo como argumento, e aí a diferença é só quem abre o arquivo, o programa ou o shell. Dá para ver no `wc`, que só mostra o nome quando o recebe:

```bash
wc -l notas.txt
wc -l < notas.txt
```

## A saída de erro

`2>` redireciona a saída de erro, o canal 2, do mesmo jeito. Com os dois canais separados, o resultado e as queixas vão para lugares diferentes:

```bash
ls notas.txt nao-existe.txt > lista.txt 2> erros.txt
echo "lista.txt:"; cat lista.txt
echo "erros.txt:"; cat erros.txt
```

Para juntar os dois no mesmo arquivo, `2>&1` diz "a saída de erro vai para onde a saída padrão aponta **agora**". Esse agora faz a ordem importar. O shell lê os redirecionamentos da esquerda para a direita:

```bash
ls notas.txt nao-existe.txt > tudo.txt 2>&1
echo "tudo.txt:"; cat tudo.txt
ls notas.txt nao-existe.txt 2>&1 > so-a-lista.txt
echo "so-a-lista.txt:"; cat so-a-lista.txt
```

Na primeira linha, a saída padrão foi para `tudo.txt` e depois a de erro foi atrás dela. Na segunda, a saída de erro copiou o destino da saída padrão quando ele ainda era a tela, e só então a saída padrão foi para o arquivo: a mensagem de erro saiu na tela, como se fosse saída normal.

O bash tem um atalho para o primeiro caso: `&> tudo.txt` é o mesmo que `> tudo.txt 2>&1`. Ele não existe no `sh`, e a forma de acrescentar, `&>>`, só existe do bash 4 em diante; no 3.2, use `>> arquivo 2>&1`.

`/dev/null` é um arquivo especial que joga fora tudo o que recebe. Serve para calar um comando quando só o código de saída interessa:

```bash
if ls nao-existe.txt 2> /dev/null; then
  echo "achou"
else
  echo "não achou, e o ls ficou quieto"
fi
```

## Texto dentro do script

Um *here-document* manda várias linhas, escritas no próprio script, para a entrada de um comando. As linhas vão de `<<FIM` até uma linha só com `FIM`; a palavra é você quem escolhe, e `EOF` é a mais comum. Variáveis e `$( )` são trocados como em aspas duplas; com o delimitador entre aspas, `<<'FIM'`, nada é trocado:

```bash
nome=Ana
cat <<FIM
Olá, $nome.
Você tem $(grep -c . notas.txt) alunos.
FIM
cat <<'FIM'
Aqui $nome fica como está.
FIM
```

A linha do delimitador precisa estar sozinha e encostada na margem. Dentro de um `if` ou de uma função, isso quebra o recuo do código; com `<<-`, o bash tira os **tabs** do começo de cada linha, inclusive da última. Só tabs: espaços continuam lá.

```bash
if true; then
	cat <<-FIM
		Este texto foi recuado com tabs,
		e o <<- tirou todos eles.
	FIM
fi
```

Para uma linha só, o *here-string* `<<<` é mais curto: o texto depois dele vai para a entrada do comando, com uma quebra de linha no fim.

```bash
bc <<< "scale=2; 10 / 3"
tr ',' '\n' <<< "ana,bruno,carla"
```

## Pipes e o código de saída

O `|` liga a saída padrão de um comando à entrada do seguinte. Só a saída padrão: a de erro continua indo para a tela, e é por isso que uma queixa no meio de um pipeline aparece mesmo com o resultado indo adiante. Para mandar as duas pelo cano, `2>&1 |`.

O código de saída de um pipeline é o do **último** comando. Um `grep` que não achou nada, no começo do cano, passa despercebido:

```bash
grep Leste vendas.csv | sort
echo "código do pipeline: $?"
grep Leste vendas.csv | sort
echo "códigos de cada parte: ${PIPESTATUS[*]}"
```

`PIPESTATUS` guarda o código de cada parte do último pipeline, e precisa ser lido logo depois dele, porque o comando seguinte já o substitui. Outra saída é `set -o pipefail`, que faz o pipeline falhar quando qualquer parte falha; ele aparece de novo no capítulo de scripts robustos.

O `tee` é um T no meio do cano: copia a entrada para um arquivo e também para a saída, e o pipeline segue. Aqui o arquivo `avisos.log` fica com as linhas inteiras, e a tela mostra só a hora e a mensagem:

```bash
grep WARN app.log | tee avisos.log | cut -d' ' -f2,4-
```

Clique em **Etapas** para ver o que passa por cada parte. `tee -a` acrescenta em vez de apagar o arquivo.

## Substituição de processo

Alguns comandos precisam de dois arquivos, como o `diff` e o `comm`, e às vezes o que você tem são duas saídas de comando. `<(comando)` roda o comando e se comporta como o nome de um arquivo com a saída dele, sem arquivo temporário. É o mesmo truque do `done < <(comando)` do capítulo de laços.

O `comm` compara duas listas ordenadas. Com `-23`, ele mostra só as linhas que estão na primeira e não na segunda; aqui, os usuários do sistema que não têm notas:

```bash
comm -23 <(cut -d: -f1 usuarios.txt | sort) <(cut -d' ' -f1 notas.txt | sort)
```

`diff <(sort a.txt) <(sort b.txt)` compara dois arquivos sem ligar para a ordem das linhas. A substituição de processo é do bash, do zsh e do ksh, e não existe no `sh`.

## Agrupar comandos

Para mandar a saída de vários comandos para o mesmo lugar, agrupe-os entre chaves e redirecione o grupo uma vez só. As chaves precisam de espaço depois do `{`, e o último comando termina com `;` ou com uma quebra de linha antes do `}`:

```bash
{
  echo "Relatório de vendas"
  echo "Vendas no Norte: $(grep -c ,Norte, vendas.csv)"
  grep ,Norte, vendas.csv
} > relatorio.txt
tail -n 3 relatorio.txt | cut -d, -f3,4 | sort -t, -k2 -n
```

A última linha lê o relatório de volta: as três vendas, só com o produto e a quantidade, da menor para a maior. O arquivo é aberto uma vez, e não a cada `>>`, e o grupo também pode ir para um pipeline: `{ ...; } | sort`. Com parênteses no lugar das chaves, o grupo roda numa cópia do shell, e um `cd` ou uma variável lá dentro não muda o resto do script.
