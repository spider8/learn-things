## O que é o shell

O shell é o programa que lê o que você digita no Terminal e transforma em programas rodando. Você escreve uma linha, ele separa a linha em palavras, acha o programa com o nome da primeira palavra, entrega as outras como argumentos e espera ele terminar. Depois mostra o prompt de novo.

No macOS o shell interativo padrão é o zsh, mas os scripts deste curso são de **bash**, o shell mais comum em servidores Linux, em contêineres e em scripts de instalação. O app usa sempre o `/bin/bash` que vem com o macOS, a versão 3.2. Quando algo mudar nas versões mais novas, o texto avisa.

Um script de shell é só isso: as mesmas linhas que você digitaria, guardadas num arquivo para rodar de novo quantas vezes quiser.

```bash
echo "Olá, shell!"
date +%Y
```

Clique em **Executar**. O `echo` escreve os argumentos dele na saída e pula uma linha. O `date` é um programa à parte, em `/bin/date`, e `+%Y` é o argumento que pede só o ano.

## Comandos e argumentos

O shell separa a linha nos espaços. A primeira palavra é o comando; as outras são argumentos, e cada programa decide o que fazer com elas. Opções são argumentos que começam com `-` por convenção, não por regra do shell.

```bash
echo um   dois      três
echo "um   dois      três"
```

Na primeira linha o `echo` recebeu três argumentos e os juntou com um espaço cada. Na segunda, as aspas fizeram o texto inteiro, com os espaços, chegar como um argumento só. Essa diferença, entre o que vira uma palavra e o que vira várias, é a fonte de metade dos defeitos em shell script, e volta no próximo capítulo.

O que o programa recebe é uma **lista de textos**, chamada *argv* (de *argument vector*). O item 0 é o nome do comando, o item 1 é o primeiro argumento, e assim por diante. As aspas não fazem parte de nenhum item: elas são uma instrução para o shell, "não corte aqui", e somem antes de o programa rodar. O `echo` não tem como saber se você escreveu `"oi"` ou `oi`, e `ls "-l"` faz o mesmo que `ls -l`.

```figure command-to-argv
Da linha digitada à lista de argumentos. As aspas dizem onde não cortar e somem antes de o programa rodar.
```

O que separa as palavras são os espaços e os tabs fora das aspas. Além deles, sete caracteres encerram a palavra mesmo sem espaço por perto, os *metacaracteres*: `|`, `&`, `;`, `(`, `)`, `<` e `>`. É por isso que `echo a;echo b` são dois comandos. E é por isso que `echo R&D` não escreve `R&D`: o `&` encerra o primeiro comando, que imprime `R`, e o shell sai à procura de um programa chamado `D`. Com aspas, `echo "R&D"`, o `&` volta a ser uma letra como as outras.

Vários comandos podem ir na mesma linha, separados por `;`. Tudo depois de um `#` no começo de uma palavra é comentário.

```bash
echo primeiro; echo segundo   # dois comandos, uma linha
```

## printf: saída com formato

O `echo` é bom para frases. Para controlar o formato, use o `printf`: o primeiro argumento é um modelo, e cada `%s` é trocado pelo próximo argumento. Ele não pula linha sozinho; o `\n` no modelo é que pula.

```bash
printf '%s tem %s anos\n' Ana 31
printf '%-8s|%5s|\n' caneta 2.50 caderno 18.90
printf '%05.1f\n' 3.14159
```

O `%-8s` ocupa 8 colunas alinhado à esquerda; `%5s`, 5 colunas à direita. Quando há mais argumentos que `%`, o `printf` reusa o modelo, e é por isso que a segunda linha imprimiu duas linhas. `%d` é para inteiros e `%f` para números com casas.

Um cuidado com acentos: no bash 3.2 a largura conta bytes, não letras. Um `ç` ou um `é` ocupam dois bytes, e a coluna com eles sai uma posição mais curta.

> Prefira o `printf` quando a saída precisa sair exata. O `echo` muda de comportamento entre shells e sistemas (o `-n` e o `-e` não são iguais em todo lugar), e no `printf` os formatos básicos valem em todos.

Só o separador de casas muda, com o idioma. Os números aqui usam ponto porque o app roda todos os scripts com a localidade do inglês (`LANG=en_US.UTF-8`), qualquer que seja o idioma dele; num Terminal em português, `printf '%.2f' 3.14` dá `invalid number`, porque ele espera `3,14`. Com `export LC_NUMERIC=C` no começo do script, o ponto vale em qualquer máquina.

## Um arquivo de script

Para virar script, as linhas vão para um arquivo, por convenção terminado em `.sh`. A primeira linha, o *shebang*, diz qual programa deve ler o arquivo quando ele é rodado direto:

```bash,ignore
#!/bin/bash
# greeting.sh: diz olá
echo "Olá de um script!"
```

Há duas maneiras de rodar. `bash greeting.sh` pede ao bash para ler o arquivo, e o shebang nem é consultado. `./greeting.sh` roda o arquivo como programa, e aí ele precisa da permissão de execução, dada uma vez com `chmod +x greeting.sh`. O `./` é necessário porque o shell só procura comandos nas pastas do `PATH`, e a pasta atual não está nele.

```console
$ chmod +x greeting.sh
$ ./greeting.sh
Olá de um script!
```

Quem lê o shebang é o **sistema**, e não o shell. Ao rodar `./greeting.sh`, o sistema abre o arquivo, vê que ele começa com `#!` e roda no lugar dele o programa que está escrito ali, com o caminho do arquivo como argumento: `/bin/bash ./greeting.sh`. Um script em Python que começa com `#!/usr/bin/python3` funciona pelo mesmo caminho.

Cada arquivo guarda nove permissões, três para cada tipo de pessoa: o **dono**, o **grupo** e os **outros**. As três são ler (`r`), escrever (`w`) e executar (`x`), e o `ls -l` mostra as nove em fila, com um `-` no lugar de cada uma que falta. Em número, `r` vale 4, `w` vale 2 e `x` vale 1; a soma de cada trio é um dígito, e `rwxr-xr-x` é 755. Um arquivo novo nasce com 644, `rw-r--r--`: ninguém ganha o `x`, nem quem criou. O `chmod +x` acrescenta o `x` nos três trios; o `chmod 755` escreve as nove permissões de uma vez.

```figure permission-bits
Ligue e desligue as permissões e veja o que o dono ainda consegue fazer com o script.
```

Repare no 111, em que só há `x`. O sistema aceita rodar o arquivo e chama o bash, mas quem precisa ler as linhas é o bash, e sem o `r` ele não consegue. Um script precisa do `r` e do `x`; um programa compilado precisa só do `x`. Numa pasta o `x` quer dizer outra coisa: poder entrar nela e chegar aos arquivos que estão dentro.

Nos exercícios o app roda o seu script como `bash name.sh`, numa pasta temporária só daquele teste.

## Todo comando termina com um código

Quando um programa termina, ele devolve ao shell um número de 0 a 255, o **código de saída**. Zero quer dizer sucesso; qualquer outro número, algum tipo de falha. O shell guarda o código do último comando em `$?`.

```bash,erro:No such file or directory
ls /bin/bash
echo "código: $?"
ls /does-not-exist
echo "código: $?"
```

O `ls` que não achou o arquivo escreveu uma mensagem e devolveu 1. No Linux, o `ls` devolve 2 nesse caso: além do zero, cada programa escolhe os seus números, e o manual dele diz quais. Repare que a mensagem dele saiu em vermelho: ela foi para a **saída de erro**, um canal separado da saída normal. Programas bem-comportados escrevem resultados na saída padrão e queixas na saída de erro, para quem usa o resultado não receber as queixas misturadas.

O seu script também termina com um código: o do último comando que rodou, ou o número que você der ao `exit`. Para escrever na saída de erro, redirecione o `echo` com `>&2`:

```bash,falha
echo "procurando o arquivo..."
echo "erro: arquivo não encontrado" >&2
exit 1
echo "esta linha nunca roda"
```

O `exit` encerra o script na hora. O código de saída é como um script conta, a quem o chamou, se deu certo: é ele que o `if`, o `&&` e o `||` olham. Em `a && b`, o `b` só roda se o `a` terminou com 0; em `a || b`, só se o `a` falhou. O capítulo de condicionais volta aos três.

## true, false e o código 127

Dois comandos existem só pelo código que devolvem: `true` termina com 0 e `false` com 1. E quando o shell não acha o comando, o código é 127:

```bash,erro:command not found
true; echo "true: $?"
false; echo "false: $?"
ehco "erro de digitação"
echo "código: $?"
```

O script continuou depois do erro: o bash, por padrão, segue para a próxima linha mesmo quando um comando falha. No capítulo de scripts robustos você vai ver como mudar isso.

O 127 tem um vizinho, o 126: o arquivo existe, mas não pôde ser executado, quase sempre por falta do `x`. Acima de 128, o código conta que o programa não terminou sozinho, foi morto por um sinal: 130 é o Ctrl-C, e o capítulo de processos explica o resto. O número cabe em 8 bits, então só há códigos de 0 a 255, e o que passa disso dá a volta: `exit 256` termina com 0, que quer dizer sucesso, e `exit -1` termina com 255.

## Quem é o comando

A primeira palavra da linha é um nome, e o shell precisa descobrir de quem. Se o nome tem uma `/`, como `/bin/ls` ou `./greeting.sh`, ele já é um caminho, e o shell vai direto ao arquivo. Se não tem, o shell procura nesta ordem: uma **função** definida no script, um **comando embutido** (*builtin*), que é código do próprio bash, e por último as pastas do `PATH`, da esquerda para a direita, parando na primeira que tiver um arquivo com esse nome.

```figure command-lookup
Onde o shell procura o comando, na ordem. Com uma barra no nome ele não procura: vai direto ao arquivo.
```

O `type` faz a mesma busca e conta o que achou. Com `-a`, ele mostra todos os donos do nome, e não só o que ganha:

```bash
type cd
type awk
type -a printf
```

Um programa em arquivo roda em três tempos. O shell faz uma cópia de si mesmo (*fork*), a cópia vira o programa pedido (*exec*) e o shell espera por ela (*wait*) para recolher o código de saída. O embutido não passa por nada disso, porque o shell já é ele. É por isso que o `cd` só pode ser embutido: um programa separado mudaria a pasta **dele** e terminaria, e a do shell continuaria a mesma.

Criar um processo custa pouco, mas custa toda vez. No Mac em que este curso foi escrito, tirar a pasta de mil caminhos com o programa `basename` levou 1,4 segundo; com uma expansão do próprio bash, que você vai ver no capítulo de expansões, 5 milésimos de segundo. Uma vez no script, a diferença não aparece. Dentro de um laço de mil voltas, ela é o tempo todo do script. O capítulo de processos mostra a cópia e a espera por dentro.
