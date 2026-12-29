## Como o sed lê

O `sed` (*stream editor*) dá uma volta para cada linha da entrada. Ele copia a linha para uma área de trabalho, o **espaço de padrão**; roda ali os comandos que você deu, na ordem em que foram escritos; imprime o que sobrou no espaço de padrão; e começa a volta da próxima linha. O arquivo original não muda: o que sai é uma cópia editada, na saída padrão.

Quase tudo que surpreende no `sed` sai dessa volta: por que uma linha aparece duas vezes, por que um comando não rodou, por que uma troca não enxerga a linha de baixo. Como só há uma linha na memória de cada vez, um arquivo de qualquer tamanho passa por ele com o mesmo gasto de memória.

O comando mais usado é o `s`, de substituir: `s/procura/troca/`. Na primeira linha do exemplo, o `sed` tira os espaços em volta do `=` das linhas que têm `porta`; na segunda, o `grep` mostra que o arquivo continua igual:

```bash
sed 's/ = /=/' servidor.conf | grep porta
grep porta servidor.conf
```

O que vem entre as barras é uma expressão regular básica, a mesma do guia de expressões regulares. Sempre entre aspas simples, para o shell não mexer em `$`, `*` ou espaços.

## Trocar: s, g e a ocorrência

Sem nada depois da última barra, o `s` troca só a **primeira** ocorrência de cada linha. Com `g` no fim, troca todas. Com um número, troca só aquela ocorrência. `I` ignora maiúsculas e minúsculas; o `sed` do macOS aceita, e o do Linux (GNU) também:

```bash
echo 'banana' | sed 's/a/o/'
echo 'banana' | sed 's/a/o/g'
echo 'banana' | sed 's/a/o/2'
echo 'Erro, ERRO e erro' | sed 's/erro/falha/Ig'
```

O GNU aceita juntar número e `g` (`s/a/o/2g`, "da segunda em diante"); o `sed` do macOS recusa com `more than one number or 'g' in substitute flags`.

A barra é só o costume. O caractere logo depois do `s` vira o delimitador, e isso salva quando o texto tem barras. Compare a troca de um caminho com barras escapadas e com `|`:

```bash
echo '/var/log/app.log' | sed 's/\/var\/log/\/tmp/'
echo '/var/log/app.log' | sed 's|/var/log|/tmp|'
head -3 access.log | cut -d' ' -f4 | sed 's|/|-|g'
```

Com `|` como delimitador, a barra vira um caractere comum. Na última linha, as barras da data do log de acesso viram hífens; clique em **Etapas** para ver o `cut` pegar a data e o `sed` trocar as barras.

## O que casou: & e grupos

Na troca, `&` quer dizer "o trecho que casou". Serve para enfeitar ou marcar algo sem precisar repetir o padrão:

```bash
grep -o 'took=[0-9]*ms' app.log | head -3 | sed 's/[0-9][0-9]*/[&]/'
```

Para reaproveitar só um pedaço, guarde-o num grupo. Na regex básica, o grupo é `\(` e `\)`, e `\1`, `\2`... trazem cada um de volta na troca. Na estendida, ligada com `-E`, os parênteses ficam sem barra. As duas linhas viram a data de `2026-11-02` para `02/11/2026`; a segunda usa `|` para a barra da data não precisar de escape:

```bash
sed -n '2p' vendas.csv | sed 's/^\([0-9]\{4\}\)-\([0-9]\{2\}\)-\([0-9]\{2\}\)/\3\/\2\/\1/'
sed -n '2p' vendas.csv | sed -E 's|^([0-9]{4})-([0-9]{2})-([0-9]{2})|\3/\2/\1|'
```

O que a expressão casou e a troca não citou some da linha. Aqui os hifens da data casaram fora dos grupos, por isso não aparecem no resultado:

```figure sed-groups
Cada par de parênteses guarda um pedaço, e a troca diz onde ele volta. Mude a troca e siga os fios.
```

Lembre do aviso do guia de expressões regulares: o `sed` do macOS não entende `\d`, `\w` nem `\b`. Use `[0-9]`, `[[:alnum:]_]` e `[[:<:]]`.

## Escolher linhas: endereços e -n

Um comando pode vir com um endereço na frente, e aí só vale para as linhas que o endereço escolhe. O endereço pode ser um número de linha, `$` (a última), uma regex entre barras ou uma faixa com vírgula: `3,5`, ou `/começo/,/fim/`.

O comando `p` imprime a linha na hora em que roda, e o fim da volta imprime de novo: são duas impressões diferentes, e `p` sozinho duplica as linhas escolhidas. Por isso ele quase sempre vem com `-n`, que desliga a impressão do fim da volta e deixa sair só o que você pedir:

```bash
sed -n '1p' vendas.csv
sed -n '$p' vendas.csv
sed -n '3,5p' vendas.csv
sed -n '/ERROR/p' app.log
```

```figure sed-cycle
A volta que o sed dá em cada linha. O p imprime na hora, e o fim da volta imprime de novo, a menos que haja -n. Troque o script e siga os comandos.
```

A faixa com duas regex começa na primeira linha que casa com a primeira e vai até a próxima que casa com a segunda. É o jeito de extrair um trecho entre marcadores, como o bloco do banco no arquivo de configuração, que vai do comentário até a linha vazia. As **Etapas** mostram o bloco inteiro e depois o `sed '1d;$d'` tirando as duas pontas:

```bash
sed -n '/^# Banco/,/^$/p' servidor.conf | sed '1d;$d'
```

A cada linha, o `sed` faz uma pergunta só: com a faixa fechada, procura o começo; com ela aberta, procura o fim. Disso saem três regras que o nome "faixa" esconde. Se o fim nunca aparecer, ela vai até a última linha do arquivo. Depois do fim, ela **reabre** no próximo começo. E o fim não é testado na linha que abriu a faixa, mesmo que esteja nela:

```bash
printf '%s\n' a INI b FIM c INI d | sed -n '/INI/,/FIM/p' | paste -sd' ' -
printf '%s\n' a 'INI FIM' b FIM c | sed -n '/INI/,/FIM/p' | paste -sd' ' -
```

```figure sed-range
O que a faixa procura em cada linha, e o que sai. Clique nas linhas para trocar onde ficam o começo e o fim.
```

## Apagar, negar e combinar

`d` apaga a linha: esvazia o espaço de padrão e encerra a volta ali mesmo. Os comandos que vêm depois dele nem rodam, e a impressão do fim também não. Com um endereço, apaga só as escolhidas. A ordem conta: um `p` antes do `d` imprime a linha, e um `p` depois nunca chega a rodar:

```bash
printf 'a\nb\nc\n' | sed '2p;2d' | paste -sd' ' -
printf 'a\nb\nc\n' | sed '2d;2p' | paste -sd' ' -
```

Vários comandos vão separados por `;` ou cada um num `-e`. As duas linhas fazem o mesmo, um arquivo de configuração sem comentários nem linhas vazias:

```bash
sed '/^#/d; /^$/d' servidor.conf
sed -e '/^#/d' -e '/^$/d' servidor.conf
```

`!` depois do endereço inverte a escolha: o comando vale para as linhas que **não** casam. O primeiro comando mostra as linhas do log que não são `INFO`; o segundo troca as vírgulas por ponto e vírgula em todas as linhas menos a primeira, o cabeçalho:

```bash
sed -n '/INFO/!p' app.log
sed '1!s/,/;/g' vendas.csv | head -3
```

`y/abc/xyz/` troca caractere por caractere, o `a` por `x`, o `b` por `y`, o `c` por `z`, como o `tr`. No exemplo, a vírgula também vira ponto e vírgula. Ele existe, mas o `tr`, do guia anterior, faz o mesmo e ainda aceita classes e faixas:

```bash
echo 'a,b,c' | sed 'y/abc,/xyz;/'
```

## Mais de uma linha por volta

Uma troca não enxerga a quebra de linha, porque ela não está no espaço de padrão: `s/\n/ /` nunca acha nada. O `N` resolve. Ele lê a próxima linha na mesma volta e a põe depois da atual, com um `\n` no meio, e então a troca pode agir sobre as duas:

```bash
head -4 notas.txt | sed 'N;s/\n/ | /'
```

Com um número ímpar de linhas, a última fica sem par, e o `N` não tem o que ler. O `sed` do macOS encerra ali e **perde a linha**, como manda o POSIX; o GNU a imprime. `$!N`, "em todas menos na última", dá o mesmo resultado nos dois:

```bash
printf 'a\nb\nc\n' | sed 'N;s/\n/+/'
echo "=========="
printf 'a\nb\nc\n' | sed '$!N;s/\n/+/'
```

Existe um segundo espaço, o **de guardar**, que não se esvazia entre as voltas. `h` copia o espaço de padrão para ele, `G` traz o guardado para baixo da linha atual e `x` troca os dois. Com eles, um arquivo sai de trás para a frente, porque cada volta põe a linha nova em cima das que já passaram:

```bash
sed '1!G;h;$!d' notas.txt
```

O último exemplo da figura da volta mostra esse script passo a passo. É bom saber ler um desses, que aparecem em respostas prontas pela internet. Para escrever, o `awk` do próximo guia guarda valores em variáveis com nome, e quem lê depois entende.

## Inserir, anexar e trocar linhas

`i\` insere uma linha antes da escolhida, `a\` anexa uma depois e `c\` troca a linha inteira. No `sed` do macOS, o texto vem na **linha de baixo**, depois da barra invertida; o GNU aceita tudo na mesma linha (`1i texto`), e o macOS recusa com `command i expects \ followed by text`. A forma com a quebra de linha funciona nos dois:

```bash
sed '1i\
aluno p1 p2 p3
' notas.txt
```

Com uma regex como endereço, a linha nova entra ao lado de cada linha que casar. Num script de várias linhas, cada comando fica na sua: aqui, uma porta nova logo depois de `porta`, e a linha do nível do log trocada por outra:

```bash
sed '/^porta/a\
porta_tls = 8443
/^log_nivel/c\
log_nivel = debug
' servidor.conf
```

## Editar o arquivo: sed -i

Até aqui, o arquivo nunca mudou. `-i` edita no lugar: o `sed` grava o resultado no próprio arquivo. No macOS, `-i` sempre pede o sufixo da cópia de segurança como argumento seguinte; para não guardar cópia, o sufixo é vazio, `-i ''`. No GNU é só `-i`. A forma que funciona nos dois é dar um sufixo colado, `-i.bak`, que guarda o original em `arquivo.bak`.

Faça isso numa cópia enquanto experimenta. Os exemplos copiam o `servidor.conf` antes de mexer:

```bash
cp servidor.conf copia.conf
sed -i '' 's/^porta = .*/porta = 9090/' copia.conf
grep porta copia.conf
```

```bash
cp servidor.conf copia.conf
sed -i.bak 's/^log_nivel = .*/log_nivel = debug/' copia.conf
grep log_nivel copia.conf copia.conf.bak
```

O `-i` do GNU, sem sufixo, no macOS dá um erro estranho. O `sed` toma `'s/8080/9090/'` como o sufixo e o nome do arquivo como o script: `copia.conf` vira o comando `c`, que reclama:

```bash,falha,erro:command c expects
cp servidor.conf copia.conf
sed -i 's/8080/9090/' copia.conf
```

## Receitas para arquivos de configuração

Trocar um valor pela chave é um `s` com `^` na frente, para não pegar outra chave que termine igual (`banco` está dentro de `usuario_banco`). Comentar uma linha é trocar o começo dela, `^`, por `# `; descomentar é tirar o `# ` de volta:

```bash
sed 's/^banco = .*/banco = testes/' servidor.conf | grep banco
sed '/^host/s/^/# /' servidor.conf | grep host
sed 's/^# \(senha\)/\1/' servidor.conf | grep senha
```

Tirar os espaços do começo e do fim são duas trocas, uma ancorada em cada ponta. Os colchetes no fim só servem para mostrar onde a linha começa e termina:

```bash
printf '   porta = 80   \n' | sed 's/^[[:space:]]*//; s/[[:space:]]*$//' | sed 's/.*/[&]/'
```

## Quando preferir awk ou tr

O `sed` é a ferramenta para trocar texto por padrão e escolher linhas por endereço. Para trocar um caractere por outro, o `tr` é mais curto. Para trabalhar com colunas, o `cut` ou o `awk`, do próximo guia, dizem o que você quer sem regex. As duas linhas pegam o produto de cada venda; a primeira com `sed`, a segunda com `cut`:

```bash
tail -n +2 vendas.csv | sed 's/^[^,]*,[^,]*,\([^,]*\),.*/\1/' | head -3
tail -n +2 vendas.csv | cut -d, -f3 | head -3
```

Se o trabalho envolve contas, somas ou comparar números, é `awk`. Se o `sed` começa a precisar de vários `-e` com grupos e faixas, vale a pena ver se outra ferramenta resolve em uma linha.

## Cola

```cola
sed 's/a/b/' arq          troca a primeira ocorrência de cada linha
s/a/b/g                   troca todas
s/a/b/2                   troca só a segunda
s/a/b/I                   ignora maiúsculas e minúsculas
s|/a|/b|                  outro delimitador
&                         na troca, o trecho que casou
\(...\)  \1               grupo e retrovisor (básica)
-E  (...)  \1             grupo e retrovisor (estendida)
-n  p                     imprime só as linhas pedidas
3p  $p  /re/p             linha 3, última linha, linhas que casam
3,5p  /ini/,/fim/p        faixas de linhas
d                         apaga a linha e encerra a volta
/re/!cmd                  o comando vale onde não casa
cmd1; cmd2  -e c1 -e c2   vários comandos
$!N                       junta a próxima linha à atual, com \n no meio
h  G  x                   guarda, traz de volta, troca os dois espaços
y/abc/xyz/                troca caractere por caractere
i\  a\  c\                insere antes, anexa depois, troca a linha
                          (no macOS, o texto vai na linha de baixo)
-i ''                     edita o arquivo no lugar (macOS)
-i.bak                    edita no lugar e guarda o original (macOS e GNU)
```
