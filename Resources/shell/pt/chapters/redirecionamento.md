## A saída para um arquivo

Um programa rodando é um *processo*, e todo processo tem uma tabela de **descritores de arquivo**. Cada linha da tabela tem um número e aponta para um arquivo aberto, e é pelo número que o programa lê e escreve. As três primeiras têm papel combinado: 0 é a entrada padrão, 1 é a saída padrão e 2 é a saída de erro. Do 3 em diante ficam os arquivos que o próprio programa abre.

O programa não abre os três primeiros, ele os **herda**. A tabela é copiada de quem o criou, e no Terminal os três números apontam para a janela porque os do seu shell também apontam. Um redirecionamento mexe nessa cópia antes de o programa começar. `> saida.txt` quer dizer "abra `saida.txt` e ponha na linha 1", e o programa, que só conhece o número, nem fica sabendo.

`>` manda a saída para um arquivo, criando o arquivo ou apagando o que ele tinha. `>>` acrescenta no fim:

```bash
echo "primeira" > saida.txt
echo "segunda" > saida.txt
cat saida.txt
echo "terceira" >> saida.txt
cat saida.txt
```

O `>` esvazia o arquivo antes de o comando começar, e por isso `sort dados.txt > dados.txt` não ordena nada: quando o `sort` abre o arquivo para ler, ele já está vazio. Grave num arquivo novo e renomeie depois.

O mesmo `>` apaga, sem perguntar, um arquivo que você queria guardar. Com `set -C`, ele passa a recusar um arquivo que já existe, e quem quer mesmo apagar escreve `>|`:

```bash,erro:cannot overwrite existing file
set -C
echo "primeira" > saida.txt
echo "segunda" > saida.txt
cat saida.txt
echo "terceira" >| saida.txt
cat saida.txt
```

`<` faz o contrário: a entrada do comando passa a vir de um arquivo. Muitos programas aceitam o nome do arquivo como argumento, e aí a diferença é só quem abre o arquivo, o programa ou o shell. Dá para ver no `wc`, que só mostra o nome quando o recebe:

```bash
wc -l notas.txt
wc -l < notas.txt
```

## A saída de erro

`2>` redireciona a saída de erro, a linha 2 da tabela, do mesmo jeito. Com as duas saídas separadas, o resultado e as queixas vão para lugares diferentes:

```bash
ls notas.txt nao-existe.txt > lista.txt 2> erros.txt
echo "lista.txt:"; cat lista.txt
echo "erros.txt:"; cat erros.txt
```

Para juntar as duas no mesmo arquivo, `2>&1` copia para a linha 2 o que está na linha 1 **agora**. Ele copia o destino e não amarra uma linha à outra, e é isso que faz a ordem importar. O shell aplica os redirecionamentos da esquerda para a direita:

```bash
ls notas.txt nao-existe.txt > tudo.txt 2>&1
echo "tudo.txt:"; cat tudo.txt
ls notas.txt nao-existe.txt 2>&1 > so-a-lista.txt
echo "so-a-lista.txt:"; cat so-a-lista.txt
```

Na primeira linha, a saída padrão foi para `tudo.txt` e depois a de erro foi atrás dela. Na segunda, a saída de erro copiou o destino da saída padrão quando ele ainda era a tela, e só então a saída padrão foi para o arquivo: a mensagem de erro saiu na tela, como se fosse saída normal.

```figure fd-table
A tabela de descritores, redirecionamento a redirecionamento. `2>&1` copia para onde a saída padrão aponta naquele instante.
```

Cada arquivo aberto guarda também uma **posição**, o ponto em que a próxima escrita vai cair. É por isso que `> tudo.txt 2> tudo.txt` não serve para juntar as duas saídas. São duas aberturas do mesmo arquivo, cada uma com a sua posição, e as duas começam do zero:

```bash
ls notas.txt nao-existe.txt > tudo.txt 2> tudo.txt
cat tudo.txt
```

O `ls` escreveu primeiro a mensagem de erro, e depois a lista, de dez bytes, caiu por cima do começo dela. Com `2>&1` há uma abertura só, com uma posição só, e cada escrita continua de onde a anterior parou.

O bash tem um atalho para o primeiro caso: `&> tudo.txt` é o mesmo que `> tudo.txt 2>&1`. Ele não existe no `sh`, e a forma de acrescentar, `&>>`, só existe do bash 4 em diante; no 3.2, use `>> arquivo 2>&1`.

`/dev/null` é um arquivo especial que joga fora tudo o que recebe. Serve para calar um comando quando só o código de saída interessa:

```bash
if ls nao-existe.txt 2> /dev/null; then
  echo "achou"
else
  echo "não achou, e o ls ficou quieto"
fi
```

Quem abre o arquivo de um redirecionamento é o seu shell, antes de o comando existir. Isso explica uma queixa comum: `sudo comando > /etc/arquivo` responde `Permission denied`. O `sudo` dá poderes ao comando, mas quem tentou abrir o arquivo foi o shell, que não tem nenhum. O conserto é deixar a escrita para um programa que também rode com `sudo`: `comando | sudo tee /etc/arquivo > /dev/null`.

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

As partes de um pipeline rodam **ao mesmo tempo**, cada uma no seu processo. `sleep 1 | sleep 1 | sleep 1` leva um segundo, e não três. Entre cada duas fica o **cano**, um pedaço de memória do sistema que no macOS guarda até 64 KiB. Quem escreve põe bytes de um lado e quem lê os tira do outro. Se o cano enche, quem escreve para e espera; se fica vazio, quem espera é quem lê. É assim que um pipeline com `grep` e `cut` trata um arquivo de 50 GB com pouca memória: só fica guardado o que está dentro do cano. O `sort` é a exceção, porque precisa de todas as linhas antes de escrever a primeira.

```figure pipeline-live
O que acontece dentro do cano: ele enche, quem escreve espera, e quem escreve sem leitor é morto pelo SIGPIPE.
```

O fim também passa pelo cano. Quem lê só descobre que acabou quando **todos** os que escrevem fecharam a ponta deles, e é por isso que o `wc -l` só responde no final. No sentido contrário, quem escreve num cano que ninguém mais lê recebe do sistema um sinal, o **SIGPIPE**, e morre. É o que faz `seq 1 40000 | head -n 1` parar cedo: o `head` foi embora depois da primeira linha.

O código dessa morte é 141, que é 128 mais 13, o número do SIGPIPE. Ele só aparece quando há muita saída:

```bash
seq 1 100 | head -n 1
echo "pouca saída: ${PIPESTATUS[*]}"
seq 1 40000 | head -n 1
echo "muita saída: ${PIPESTATUS[*]}"
```

As cem linhas couberam no cano, e o `seq` já tinha terminado bem quando o `head` saiu. As quarenta mil não couberam, e o `seq` morreu escrevendo. É por isso que um script que olha esses códigos passa em todos os testes e falha no dia em que o arquivo cresce; o capítulo de scripts robustos volta a isso.

Um programa que escreve para um cano junta a saída em blocos de alguns KiB, em vez de mandar cada linha na hora, como faz na tela. Num `tail -f app.log | grep ERROR | cut -c1-80`, as linhas demoram a aparecer, e parece que tudo travou. `grep --line-buffered` manda uma linha de cada vez.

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

Alguns comandos precisam de dois arquivos, como o `diff` e o `comm`, e às vezes o que você tem são duas saídas de comando. `<(comando)` roda o comando e se comporta como o nome de um arquivo com a saída dele, sem arquivo temporário. É o mesmo truque do `done < <(comando)` do capítulo de laços. O nome existe de verdade: `echo <(true)` imprime `/dev/fd/63`, o descritor em que o bash deixou a ponta de um cano.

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

A última linha lê o relatório de volta: as três vendas, só com o produto e a quantidade, da menor para a maior. O arquivo é aberto uma vez, e não a cada `>>`, e o grupo também pode ir para um pipeline: `{ ...; } | sort`. Com parênteses no lugar das chaves, o grupo roda numa cópia do shell, um **subshell**, e um `cd` ou uma variável lá dentro não muda o resto do script. O próximo capítulo compara as duas formas.

## Outros descritores

O `exec` sem comando nenhum aplica o redirecionamento ao próprio shell, e ele vale daquele ponto até o fim do script. Um `exec > log.txt 2>&1` na primeira linha manda para o arquivo tudo o que vier depois.

Os números de 3 a 9 estão livres. Dá para abrir um arquivo num deles, escrever aos poucos e fechar no fim, enquanto a saída normal continua indo para a tela:

```bash
exec 3> diario.txt
echo "começou" >&3
echo "isto vai para a tela"
echo "terminou" >&3
exec 3>&-
cat diario.txt
```

`>&3` manda a saída para onde o 3 aponta, e `3>&-` fecha o 3. O arquivo foi aberto uma vez só, e a posição dele andou de uma escrita para a outra; com um `>` em cada `echo`, a segunda teria apagado a primeira.

Com um número a mais também se trocam as duas saídas de lugar, do jeito que se trocam os valores de duas variáveis. O 3 guarda o destino da saída padrão, a saída padrão recebe o da saída de erro, e a de erro fica com o que o 3 guardou:

```bash,erro:notas.txt
ls notas.txt nao-existe.txt 3>&1 1>&2 2>&3 | sed 's/^/queixa: /'
```

Agora é a mensagem de erro que passa pelo cano, e a lista, em vermelho, foi pela saída de erro. Serve para tratar as queixas de um comando com `grep` ou `sed` sem mexer no resultado dele.
