## Processo: um programa rodando

Um **processo** é um programa em execução. O arquivo `/bin/ls` é um só, mas se três janelas rodam `ls` ao mesmo tempo há três processos, cada um com a sua memória. O sistema dá a cada um um número, o **PID**. No bash, `$$` é o número do shell que está rodando o script, e `$PPID` é o de quem o criou, o **pai**:

```bash
echo "eu sou o processo $$, criado pelo $PPID"
ps -o pid,ppid,command -p $$
```

Além do programa e da memória, um processo tem uma pasta atual, um ambiente (as variáveis exportadas) e uma tabela de descritores. As três coisas ele recebe do pai no nascimento, **por cópia**. O filho pode mudar a cópia dele à vontade, e o pai não fica sabendo. É por isso que um script não consegue mudar a pasta do Terminal que o chamou.

No sentido contrário, do filho para o pai, passa muito pouco. O que ele escreve sai pelos descritores, e quando termina ele deixa um número, o código de saída. O número só tem espaço para os valores de 0 a 255, e um valor maior dá a volta:

```bash
bash -c 'exit 300'
echo "300 virou $?"
```

## Fork, exec e wait

Para rodar um programa externo, o bash faz três pedidos ao sistema. O **fork** cria um processo novo que é uma cópia do bash, com as mesmas variáveis, a mesma pasta e os mesmos descritores. O **exec**, pedido pela cópia, troca o programa que está nela: sai o bash, entra o `/bin/ls`, e o número do processo continua o mesmo. O **wait**, pedido pelo bash original, espera a cópia terminar e recolhe o código, que vai para `$?`.

Entre o fork e o exec, quem está rodando ainda é o bash, só que dentro da cópia. É ali que ele abre os arquivos dos redirecionamentos e troca as linhas da tabela, sem estragar a tabela do shell.

```figure fork-exec-wait
O que o shell faz para cada comando externo. Compare com o cd, que não cria processo nenhum.
```

A figura mostra de onde vêm os códigos do primeiro capítulo. O 127 e o 126 são da cópia, que não conseguiu virar o programa. Um código acima de 128 quer dizer que um sinal matou o processo antes de ele escolher o seu.

Um embutido, como `cd` ou `read`, roda dentro do próprio bash, sem nada disso. Precisa ser assim: um `cd` feito num filho mudaria a pasta do filho. Também sai mais barato. Neste Mac, mil chamadas de `basename` num laço levaram 1,4 segundo, e a mesma conta com `${caminho##*/}`, que não cria processo, levou 0,005.

O `exec` também existe como comando. `exec programa` pula o fork: o próprio bash vira o programa, e as linhas de baixo não rodam. Ele aparece no fim de scripts que só preparam o ambiente e entregam o lugar a outro programa.

```bash
echo "preparando"
exec echo "agora o processo é do echo"
echo "esta linha não roda"
```

## Subshell ou outro bash

Às vezes o bash faz o fork e não faz o exec. O filho continua sendo bash, e como é uma cópia da memória, ele tem todas as variáveis, até as que não foram exportadas. Isso é um **subshell**. Parênteses criam um, e também o fazem o `$( )`, o `&` e cada parte de um pipeline.

Já `bash script.sh` faz o fork **e** o exec. O filho começa do zero como um bash novo e só conhece o que veio pelo ambiente. E há duas formas que não criam processo nenhum: as chaves, que apenas agrupam, e o `source`, que lê um arquivo e roda as linhas dele no shell atual.

| Forma | Cria processo? | Vê uma variável não exportada? | Muda o seu shell? |
| --- | --- | --- | --- |
| `{ …; }` e `source arquivo` | não | sim | **sim** |
| `( … )`, `$( )`, `&` e pipeline | sim, uma cópia | sim | não |
| `bash arquivo` | sim, um bash novo | não | não |

```figure subshell-or-child
Os mesmos comandos em seis formas. Veja o que a caixa recebe ao nascer e o que sobra quando ela some.
```

O subshell serve bem para um `cd` que não deve vazar. Quando os parênteses fecham, o script continua na pasta em que estava:

```bash
mkdir -p copia
( cd copia && echo "dentro: ${PWD##*/}" > onde.txt )
cat copia/onde.txt
[ -e onde.txt ] || echo "aqui fora não há onde.txt"
```

Uma armadilha: dentro de um subshell, `$$` continua mostrando o número do script, porque foi copiado junto com o resto. Ele não serve para dar nomes diferentes a arquivos de subshells diferentes.

## Em segundo plano: & e wait

Um `&` no fim do comando diz ao bash para fazer o fork e não esperar. O script segue na hora, e `$!` guarda o PID do filho que acabou de sair. Mais adiante, `wait` com esse número espera o filho e devolve **o código dele**:

```bash
sleep 0.2 &
filho=$!
echo "o sleep está rodando, e eu já estou aqui"
wait "$filho"
echo "ele terminou com $?"
```

É o jeito de fazer várias coisas lentas ao mesmo tempo, como baixar três arquivos. O cuidado está no fim. O `wait` sozinho espera todos os filhos, mas devolve 0 mesmo quando algum falhou. Para saber quem falhou, guarde os números e espere por um de cada vez:

```bash
tarefa() { sleep 0.2; [ "$1" -ne 2 ]; }
pids=""
falhou=0
for n in 1 2 3; do
  tarefa "$n" &
  pids="$pids $!"
done
for pid in $pids; do
  wait "$pid" || falhou=$((falhou + 1))
done
echo "falharam: $falhou"
```

O `$pids` está sem aspas de propósito. São só números, e a divisão em palavras é o que faz o laço receber um de cada vez. No próximo capítulo, um array faz esse papel sem depender disso.

```figure background-wait
Três tarefas em série e em paralelo. O wait sozinho espera, mas só o wait com o número conta quem falhou.
```

As três tarefas levaram o tempo de uma. Isso vale quando elas passam o tempo esperando, a rede ou o disco. Se todas usam o processador, o ganho para no número de núcleos. Para centenas de tarefas, criar todas de uma vez também não serve; o `xargs -P 4`, do guia de `find` e `xargs`, roda quatro por vez.

A saída de tarefas simultâneas sai misturada, na ordem em que cada uma escreve. Quando isso importa, mande cada uma para o seu arquivo e junte tudo depois do `wait`. E `wait -n`, que espera pela próxima que terminar, só existe do bash 4.3 em diante.

## Sinais: um aviso com número

Um **sinal** é um aviso que o sistema entrega a um processo. Ele não leva texto, só um número, e chega a qualquer momento. Se o programa não disse o que fazer com aquele sinal, vale a reação padrão, que quase sempre é morrer.

| Sinal | Número | De onde vem | O que acontece |
| --- | --- | --- | --- |
| `HUP` | 1 | a janela do Terminal fechou | morre |
| `INT` | 2 | Ctrl-C | morre |
| `KILL` | 9 | `kill -9` | morre, sem poder reagir |
| `PIPE` | 13 | escreveu num cano sem leitor | morre |
| `TERM` | 15 | `kill`, sem opção | morre |
| `TSTP` | 18 | Ctrl-Z | para, e pode continuar |

Os números são os do macOS. Os cinco primeiros são os mesmos no Linux, mas lá o `TSTP` é o 20, e o 18 é o `CONT`, que faz o processo voltar a andar. Num script, escreva o nome do sinal, que vale nos dois: `kill -s TERM`.

O comando `kill` tem um nome ruim: o que ele faz é mandar um sinal, e o padrão é o TERM. Um processo morto por um sinal não chegou a escolher um código, e o bash põe em `$?` o valor de 128 mais o número. `kill -l` faz a conta ao contrário:

```bash,erro:Killed: 9
sleep 5 &
kill -9 $!
wait $!
echo "código: $?"
kill -l 137
```

O bash avisa na saída de erro que o filho foi morto. O código 137 no log de um servidor é um velho conhecido: em geral, foi o sistema que matou o programa por falta de memória.

Para encerrar um programa, comece pelo TERM, que é um pedido. Ele dá ao programa a chance de salvar o que tem e apagar os temporários. O `-9` não é entregue ao programa, o sistema simplesmente o encerra, e o que estava pela metade fica pela metade. Deixe-o para quem não respondeu ao TERM.

## Reagir a um sinal: trap

`trap 'comandos' SINAL` troca a reação padrão pelos comandos que você escrever. O `$$` no exemplo faz o script mandar o sinal para si mesmo, no papel de quem apertaria Ctrl-C:

```bash
trap 'echo "recebi o Ctrl-C"' INT
kill -s INT $$
echo "e continuei"
```

O script **continuou**. O `trap` substituiu a reação padrão, que era morrer, e os comandos dele não mandam sair. Quem usa um script assim aperta Ctrl-C, vê a mensagem e não consegue pará-lo.

Se você precisa tratar o INT, termine o `trap` devolvendo a reação padrão e mandando o mesmo sinal outra vez. Assim o script morre pelo sinal, e quem o chamou vê o 130 e sabe que houve um Ctrl-C:

```bash,falha
trap 'echo "arrumando"; trap - INT; kill -s INT $$' INT
kill -s INT $$
echo "esta linha não roda"
```

Na maioria das vezes não é preciso. Para apagar temporários, basta o `trap … EXIT`, que roda no fim normal, num `exit`, num Ctrl-C ou num TERM, e não atrapalha o Ctrl-C. Só o KILL escapa dele, porque não deixa o bash fazer mais nada. O capítulo de scripts robustos parte dele, e mostra também quando o `trap` roda se há um comando demorado na frente.

O Ctrl-C também tem um alcance próprio. O Terminal manda o INT para todos os processos que estão na frente, o script e o comando que ele estiver rodando, enquanto um `kill 1234` vai só para o 1234. E um filho posto em segundo plano por um script nasce ignorando o INT: depois do Ctrl-C, ele continua. Se ele não pode sobrar, o `trap` de EXIT é o lugar do `kill` dele.

## Jobs: vários comandos numa janela só

No Terminal, o bash dá um número pequeno a cada comando que ele acompanha, e o chama de **job**. Um job está na frente, com o teclado, ou atrás, rodando sem ele, ou parado. Ctrl-Z para o que está na frente, `bg` o faz continuar atrás, `fg` o traz para a frente, e `jobs` lista todos. Isto é uma sessão inteira:

```console
$ sleep 60
^Z
[1]+  Stopped                 sleep 60
$ bg
[1]+ sleep 60 &
$ jobs
[1]+  Running                 sleep 60 &
$ fg
sleep 60
^C
$ echo $?
130
```

O caso comum é um comando que demora mais do que você esperava e prende a janela. Ctrl-Z e `bg` devolvem o prompt sem recomeçar o trabalho. Com mais de um job, `%1` e `%2` dizem de qual se fala: `fg %2`, `kill %1`. No zsh, que é o shell padrão do Terminal, os comandos são os mesmos e as mensagens mudam um pouco, como `suspended` no lugar de `Stopped`.

```figure job-control
Um job e os seus estados. Aperte as teclas e veja a transcrição: o Ctrl-C só alcança quem está na frente.
```

Quando a janela fecha, os jobs dela recebem o HUP e morrem, mesmo os que estavam atrás. Para um trabalho que precisa sobreviver, comece com `nohup comando &`, que o faz ignorar o HUP e guarda a saída em `nohup.out`. Se ele já está rodando, `disown` o tira da lista do shell, e o aviso não é mandado.

Dentro de um script esse controle vem desligado, e `fg` e Ctrl-Z não têm uso. Ali o que se usa é `&`, `$!` e `wait`.
