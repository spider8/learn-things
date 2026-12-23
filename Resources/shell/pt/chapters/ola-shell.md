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
# saudacao.sh: diz olá
echo "Olá de um script!"
```

Há duas maneiras de rodar. `bash saudacao.sh` pede ao bash para ler o arquivo, e o shebang nem é consultado. `./saudacao.sh` roda o arquivo como programa, e aí ele precisa do bit de execução, dado uma vez com `chmod +x saudacao.sh`. O `./` é necessário porque o shell só procura comandos nas pastas do `PATH`, e a pasta atual não está nele.

```console
$ chmod +x saudacao.sh
$ ./saudacao.sh
Olá de um script!
```

Nos exercícios o app roda o seu script como `bash nome.sh`, numa pasta temporária só daquele teste.

## Todo comando termina com um código

Quando um programa termina, ele devolve ao shell um número de 0 a 255, o **código de saída**. Zero quer dizer sucesso; qualquer outro número, algum tipo de falha. O shell guarda o código do último comando em `$?`.

```bash,erro:No such file or directory
ls /bin/bash
echo "código: $?"
ls /nao-existe
echo "código: $?"
```

O `ls` que não achou o arquivo escreveu uma mensagem e devolveu 1. Repare que a mensagem dele saiu em vermelho: ela foi para a **saída de erro**, um canal separado da saída normal. Programas bem-comportados escrevem resultados na saída padrão e queixas na saída de erro, para quem usa o resultado não receber as queixas misturadas.

O seu script também termina com um código: o do último comando que rodou, ou o número que você der ao `exit`. Para escrever na saída de erro, redirecione o `echo` com `>&2`:

```bash,falha
echo "procurando o arquivo..."
echo "erro: arquivo não encontrado" >&2
exit 1
echo "esta linha nunca roda"
```

O `exit` encerra o script na hora. O código de saída é como um script conta, a quem o chamou, se deu certo: é ele que o `if`, o `&&` e o `||` olham, como você vai ver no capítulo de condicionais.

## true, false e o código 127

Dois comandos existem só pelo código que devolvem: `true` termina com 0 e `false` com 1. E quando o shell não acha o comando, o código é 127:

```bash,erro:command not found
true; echo "true: $?"
false; echo "false: $?"
ehco "erro de digitação"
echo "código: $?"
```

O script continuou depois do erro: o bash, por padrão, segue para a próxima linha mesmo quando um comando falha. No capítulo de scripts robustos você vai ver como mudar isso.
