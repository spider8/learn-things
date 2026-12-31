## Guardar um valor

Uma variável é um nome para um pedaço de texto. Você cria com `name=value` e lê com um `$` na frente do nome:

```bash
name=Ana
city="São Paulo"
echo "$name mora em $city."
```

O `=` vai colado dos dois lados. Com espaço em volta, o shell lê a linha como sempre: a primeira palavra é um comando. `name = Ana` tenta rodar um programa chamado `name`, com os argumentos `=` e `Ana`.

```bash,erro:command not found
name = Ana
echo "nome: [$name]"
```

A variável ficou vazia, e ler uma variável vazia ou que nunca existiu não é erro: o resultado é texto vazio. Isso esconde muito erro de digitação, e no capítulo de scripts robustos você vai ver como o bash pode reclamar disso.

No bash toda variável guarda texto; não há tipo inteiro ou decimal. Os nomes têm letras, números e `_`, e não começam com número. Por convenção, as variáveis do seu script ficam em minúsculas e as do ambiente, como `HOME` e `PATH`, em maiúsculas.

Quando o nome vem colado em outras letras, o bash não tem como saber onde ele termina. As chaves resolvem: `${name}` é o mesmo que `$name`, com o fim marcado.

```bash
file=report
echo "$file_2026.txt"
echo "${file}_2026.txt"
```

A primeira linha saiu só `.txt`: o bash procurou uma variável chamada `file_2026`, que não existe.

## Aspas duplas e aspas simples

Aspas duplas mantêm o texto junto, como um argumento só, mas ainda trocam o `$name` pelo valor. Aspas simples mantêm tudo como está escrito, sem trocar nada. A barra invertida protege só o caractere seguinte.

```bash
item=caneta
echo "Preço da $item: R\$ 2,50"
echo 'Preço da $item: R$ 2,50'
echo "Ela disse \"oi\" e saiu."
```

Dentro de aspas simples nada é especial, nem a barra invertida, e por isso não dá para pôr uma aspa simples lá dentro. Quando precisar, feche, escape e abra de novo: `'copo d'\''água'` são três pedaços colados num argumento só.

A terceira forma é `$'…'`: aspas simples em que a barra invertida vale. Lá dentro, `\n` é uma quebra de linha, `\t` é um tab e `\'` é uma aspa simples. `$'copo d\'água'` escreve o mesmo argumento de antes, num pedaço só, e é a única das três em que dá para escrever um tab sem apertar a tecla Tab.

## Sem aspas, o valor se desfaz

Um `$name` fora de aspas passa por mais duas etapas antes de chegar ao comando. Primeiro o valor é **dividido em palavras** nos espaços, tabs e quebras de linha. Depois, cada palavra com `*`, `?` ou `[` vira um **padrão de nomes de arquivo** (um *glob*) e é trocada pelos arquivos que casam com ela.

Veja com um arquivo que tem espaço no nome:

```bash,erro:No such file or directory
#| mkdir -p photos && echo "praia, sol e mar" > "photos/summer trip.txt"
file="photos/summer trip.txt"
cat $file
cat "$file"
```

Sem aspas, o `cat` recebeu dois argumentos, `photos/summer` e `trip.txt`, e não achou nenhum dos dois. Com aspas, recebeu o nome inteiro.

O glob aparece quando o texto tem um asterisco. Numa pasta com os arquivos `a.txt` e `b.txt`:

```bash
#| mkdir -p folder && cd folder && touch a.txt b.txt
notice="Campos com *   são obrigatórios"
echo $notice
echo "$notice"
```

Sem aspas, o `*` virou a lista de arquivos da pasta, e os três espaços viraram um só, porque o `echo` recebeu palavras soltas e as juntou com um espaço cada. A regra prática é pôr aspas em volta de toda variável, `"$name"`, a menos que você queira essa divisão de propósito.

```figure quoting-three-ways
O mesmo valor sem aspas, com aspas duplas e com aspas simples, passo a passo até a lista de argumentos. Troque o valor.
```

A divisão só acontece com o que veio de uma troca, `$name`, `$( )` ou `$(( ))`, e está fora das aspas. O que você digitou já foi cortado antes, na leitura da linha. E há lugares em que ela não acontece nem sem aspas: numa atribuição, como `copy=$name`, dentro de `[[ ]]` e no `case $name in`. Ali o bash espera um valor só, e não tem em que dividir.

O valor vazio é o caso mais traiçoeiro. Sem aspas, ele não vira um argumento vazio: ele **some**. Se `folder` está vazia, `ls $folder` roda o `ls` sem argumento nenhum e lista a pasta atual, como se estivesse tudo certo. `ls "$folder"` recebe um argumento vazio, não acha nada com esse nome e avisa.

As aspas não precisam cobrir a palavra inteira, porque pedaços colados formam um argumento só. `"$folder"/*.txt` protege o valor e deixa o asterisco livre, e é assim que se pedem os `.txt` de uma pasta com espaço no nome.

Quem diz onde o valor é cortado é a variável `IFS`, que começa com três caracteres: espaço, tab e quebra de linha. Vários deles seguidos contam como um corte só. Com outro separador a regra muda: cada um corta, e dois seguidos deixam um campo vazio no meio.

```bash
line="ana:admin::recife"
IFS=:
printf '[%s]\n' $line
```

Uma mudança assim vale para o resto do script, e tudo o que depende de espaços começa a dar errado mais adiante. Por isso o `IFS` quase sempre aparece colado antes de um `read`, onde vale só para aquele comando, como no fim deste capítulo.

> Se você testar isto no Terminal, o resultado será outro. O zsh não divide nem expande o valor de uma variável sem aspas, e `cat $name` funciona lá com qualquer nome. A regra deste capítulo é a do bash e a dos outros shells em que scripts rodam. Para experimentar com ela no Terminal, digite `bash` antes, e `exit` para voltar.

## Substituição de comando

`$(command)` roda o comando e se troca pelo que ele imprimiu, sem as quebras de linha do fim. É assim que a saída de um programa vira valor de variável:

```bash
south_sales=$(grep -c ,Sul, sales.csv)
header=$(head -n 1 sales.csv)
echo "Vendas no Sul: $south_sales"
echo "Colunas: $header"
```

O comando roda numa cópia do shell, que some quando ele termina. O que ele imprimiu fica; o que ele mudou, não: `$(cd /tmp; pwd)` vale `/tmp`, e o script continua na pasta em que estava.

O resultado também se desfaz sem aspas. Aqui as duas linhas do poema chegam ao `echo` como palavras soltas no primeiro caso, e como um texto só, com a quebra de linha no meio, no segundo:

```bash
echo $(head -n 2 poem.txt)
echo "$(head -n 2 poem.txt)"
```

Você vai encontrar a forma antiga, com crases (`` `date` ``), em scripts mais velhos. Ela faz o mesmo, mas fica difícil de ler quando uma vai dentro da outra; prefira `$( )`.

## Contas com $(( ))

Como tudo é texto, `1 + 1` não é conta para o shell. A conta vai dentro de `$(( ))`, e ali os nomes das variáveis dispensam o `$`:

```bash
quantity=12
cents=1890
total=$((quantity * cents))
echo "Total: $total centavos"
echo "7 / 2 = $((7 / 2)), e sobra $((7 % 2))"
quantity=$((quantity + 1))
echo "Agora são $quantity"
```

A aritmética do bash é só de **inteiros**: a divisão descarta as casas, e `%` dá o resto. Um número com ponto nem é aceito:

```bash,erro:invalid arithmetic operator
price=18.90
echo "dobro: $((price * 2))"
echo "a linha de cima não imprimiu nada"
```

Para decimais, chame outro programa. O `awk` faz a conta e formata o resultado com o `printf` dele. O `bc` é uma calculadora que lê a conta da entrada, e `scale` diz com quantas casas ele divide:

```bash
awk 'BEGIN { printf "%.2f\n", 50 / 3 }'
echo "scale=2; 50 / 3" | bc
```

O `awk` deu `16.67` e o `bc` deu `16.66`: o `printf` arredonda, e o `bc` corta na escala pedida. Quando a resposta precisa sair arredondada, use o `awk`.

Os inteiros também têm limites, e o bash não avisa quando você passa deles. Eles ocupam 64 bits e vão até 9223372036854775807; um a mais dá a volta e sai negativo. A divisão corta em direção ao zero, e por isso `-7 / 2` é `-3`, com resto `-1`. E um número que começa com zero é lido em base 8, em que não existe o algarismo 8:

```bash
echo $((9223372036854775807 + 1))
echo "$((-7 / 2)), resto $((-7 % 2))"
month=08
echo $((10#$month + 1))
```

O `08` de agosto é a maneira mais comum de descobrir a base 8. Sem o `10#`, que manda ler em base 10, a última linha daria `value too great for base`. E `010` não dá erro nenhum: vale 8, em silêncio.

## Lendo a entrada com read

`read name` lê **uma linha** da entrada padrão e guarda na variável. No Terminal, ele espera você digitar e apertar Enter. Num exercício, a linha vem do teste, pela entrada do script. Nos exemplos daqui não há teclado, então a entrada vem de um arquivo, com `<`, ou de um texto, com `<<<`:

```bash
read -r header < sales.csv
echo "Primeira linha: $header"
read -r first rest <<< "Ana Souza Lima"
echo "nome=$first, resto=$rest"
```

Com mais de um nome, o `read` divide a linha nos espaços: cada palavra vai para uma variável, e a última fica com tudo o que sobrou.

Com um nome só, o `read` ainda mexe na linha de duas maneiras: tira os espaços do começo e do fim, e trata a barra invertida como escape. Para ler a linha exatamente como veio, use `IFS=` (nada de separador, nada de espaço cortado) e `-r` (barra invertida é só uma barra):

```bash
text='   C:\novo\teste   '
read line <<< "$text"
echo "[$line]"
IFS= read -r line <<< "$text"
echo "[$line]"
```

```figure read-line
Dois interruptores, dois estragos: o `-r` guarda as barras, o `IFS=` guarda os espaços das pontas.
```

O `IFS=` colado antes do comando vale só para aquele `read`, e o resto do script continua com o separador normal. `IFS= read -r line` é a forma de ler uma linha sem surpresas; você vai usar muito no capítulo de laços. Para perguntar algo no Terminal, `read -r -p "Seu nome: " name` mostra o texto antes de esperar.

## Variáveis de ambiente

Uma variável do shell mora só no shell que a criou, e os programas que ele roda não a veem. O que eles veem é o **ambiente**: uma lista de pares nome e valor que todo processo recebe, em **cópia**, de quem o criou. O `export` marca uma variável para entrar nessa cópia:

```bash
name=Ana
export city=Recife
bash -c 'echo "filho: [$name] [$city]"; city=Olinda'
echo "pai: [$name] [$city]"
```

O `bash -c` cria um processo novo, um *filho*, que roda como script o texto entre aspas simples. O filho não conhece `name`, que não foi exportada. Conhece `city` e pode mudá-la à vontade, mas o que ele muda é a cópia dele, que some quando ele termina.

```figure environment-copy
O filho recebe uma cópia do que foi exportado. O que ele muda morre com ele.
```

É pelo ambiente que chegam `HOME`, `PATH` e `LANG`: o Terminal as recebeu do sistema, e cada programa que você abre ganha uma cópia. O comando `env`, sozinho, mostra a lista toda. Para mudar uma variável só para um comando, escreva a atribuição antes dele, na mesma linha: `TZ=UTC date` mostra a hora em UTC sem mudar o fuso do resto do script.

A cópia só anda num sentido, do pai para o filho. Quando você roda `bash config.sh`, as variáveis que ele cria morrem com ele. Para que elas fiquem, o arquivo precisa rodar no shell atual, com `source config.sh`, ou `. config.sh`, que é a forma antiga e vale em todos os shells:

```bash
echo 'port=8080' > config.sh
bash config.sh
echo "depois do bash: [$port]"
source ./config.sh
echo "depois do source: [$port]"
```

É assim que um script lê uma configuração escrita em variáveis, e é por isso que, depois de mudar o `~/.zshrc`, se roda `source ~/.zshrc`, e não `zsh ~/.zshrc`. O `source` roda tudo o que estiver no arquivo, com os poderes do seu script; use-o só com arquivos em que você confia.
