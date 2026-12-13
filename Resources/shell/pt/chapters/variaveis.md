## Guardar um valor

Uma variável é um nome para um pedaço de texto. Você cria com `nome=valor` e lê com um `$` na frente do nome:

```bash
nome=Ana
cidade="São Paulo"
echo "$nome mora em $cidade."
```

O `=` vai colado dos dois lados. Com espaço em volta, o shell lê a linha como sempre: a primeira palavra é um comando. `nome = Ana` tenta rodar um programa chamado `nome`, com os argumentos `=` e `Ana`.

```bash,erro:command not found
nome = Ana
echo "nome: [$nome]"
```

A variável ficou vazia, e ler uma variável vazia ou que nunca existiu não é erro: o resultado é texto vazio. Isso esconde muito erro de digitação, e no capítulo de scripts robustos você vai ver como o bash pode reclamar disso.

No bash toda variável guarda texto; não há tipo inteiro ou decimal. Os nomes têm letras, números e `_`, e não começam com número. Por convenção, as variáveis do seu script ficam em minúsculas e as do ambiente, como `HOME` e `PATH`, em maiúsculas.

Quando o nome vem colado em outras letras, o bash não tem como saber onde ele termina. As chaves resolvem: `${nome}` é o mesmo que `$nome`, com o fim marcado.

```bash
arquivo=relatorio
echo "$arquivo_2026.txt"
echo "${arquivo}_2026.txt"
```

A primeira linha saiu só `.txt`: o bash procurou uma variável chamada `arquivo_2026`, que não existe.

## Aspas duplas e aspas simples

Aspas duplas mantêm o texto junto, como um argumento só, mas ainda trocam o `$nome` pelo valor. Aspas simples mantêm tudo como está escrito, sem trocar nada. A barra invertida protege só o caractere seguinte.

```bash
produto=caneta
echo "Preço da $produto: R\$ 2,50"
echo 'Preço da $produto: R$ 2,50'
echo "Ela disse \"oi\" e saiu."
```

Dentro de aspas simples nada é especial, nem a barra invertida, e por isso não dá para pôr uma aspa simples lá dentro. Quando precisar, feche, escape e abra de novo: `'copo d'\''água'` são três pedaços colados num argumento só.

## Sem aspas, o valor se desfaz

Um `$nome` fora de aspas passa por mais duas etapas antes de chegar ao comando. Primeiro o valor é **dividido em palavras** nos espaços, tabs e quebras de linha. Depois, cada palavra com `*`, `?` ou `[` vira um **padrão de nomes de arquivo** (um *glob*) e é trocada pelos arquivos que casam com ela.

Veja com um arquivo que tem espaço no nome:

```bash,erro:No such file or directory
#| mkdir -p fotos && echo "praia, sol e mar" > "fotos/minhas férias.txt"
arquivo="fotos/minhas férias.txt"
cat $arquivo
cat "$arquivo"
```

Sem aspas, o `cat` recebeu dois argumentos, `fotos/minhas` e `férias.txt`, e não achou nenhum dos dois. Com aspas, recebeu o nome inteiro.

O glob aparece quando o texto tem um asterisco. Numa pasta com os arquivos `a.txt` e `b.txt`:

```bash
#| mkdir -p pasta && cd pasta && touch a.txt b.txt
aviso="Campos com *   são obrigatórios"
echo $aviso
echo "$aviso"
```

Sem aspas, o `*` virou a lista de arquivos da pasta, e os três espaços viraram um só, porque o `echo` recebeu palavras soltas e as juntou com um espaço cada. A regra prática é pôr aspas em volta de toda variável, `"$nome"`, a menos que você queira essa divisão de propósito.

## Substituição de comando

`$(comando)` roda o comando e se troca pelo que ele imprimiu, sem as quebras de linha do fim. É assim que a saída de um programa vira valor de variável:

```bash
vendas_sul=$(grep -c ,Sul, vendas.csv)
cabecalho=$(head -n 1 vendas.csv)
echo "Vendas no Sul: $vendas_sul"
echo "Colunas: $cabecalho"
```

O resultado também se desfaz sem aspas. Aqui as duas linhas do poema chegam ao `echo` como palavras soltas no primeiro caso, e como um texto só, com a quebra de linha no meio, no segundo:

```bash
echo $(head -n 2 poema.txt)
echo "$(head -n 2 poema.txt)"
```

Você vai encontrar a forma antiga, com crases (`` `date` ``), em scripts mais velhos. Ela faz o mesmo, mas fica difícil de ler quando uma vai dentro da outra; prefira `$( )`.

## Contas com $(( ))

Como tudo é texto, `1 + 1` não é conta para o shell. A conta vai dentro de `$(( ))`, e ali os nomes das variáveis dispensam o `$`:

```bash
quantidade=12
centavos=1890
total=$((quantidade * centavos))
echo "Total: $total centavos"
echo "7 / 2 = $((7 / 2)), e sobra $((7 % 2))"
quantidade=$((quantidade + 1))
echo "Agora são $quantidade"
```

A aritmética do bash é só de **inteiros**: a divisão descarta as casas, e `%` dá o resto. Um número com ponto nem é aceito:

```bash,erro:invalid arithmetic operator
preco=18.90
echo "dobro: $((preco * 2))"
echo "a linha de cima não imprimiu nada"
```

Para decimais, chame outro programa. O `awk` faz a conta e formata o resultado com o `printf` dele. O `bc` é uma calculadora que lê a conta da entrada, e `scale` diz com quantas casas ele divide:

```bash
awk 'BEGIN { printf "%.2f\n", 50 / 3 }'
echo "scale=2; 50 / 3" | bc
```

O `awk` deu `16.67` e o `bc` deu `16.66`: o `printf` arredonda, e o `bc` corta na escala pedida. Quando a resposta precisa sair arredondada, use o `awk`.

## Lendo a entrada com read

`read nome` lê **uma linha** da entrada padrão e guarda na variável. No Terminal, ele espera você digitar e apertar Enter. Num exercício, a linha vem do teste, pela entrada do script. Nos exemplos daqui não há teclado, então a entrada vem de um arquivo, com `<`, ou de um texto, com `<<<`:

```bash
read -r cabecalho < vendas.csv
echo "Primeira linha: $cabecalho"
read -r nome resto <<< "Ana Souza Lima"
echo "nome=$nome, resto=$resto"
```

Com mais de um nome, o `read` divide a linha nos espaços: cada palavra vai para uma variável, e a última fica com tudo o que sobrou.

Com um nome só, o `read` ainda mexe na linha de duas maneiras: tira os espaços do começo e do fim, e trata a barra invertida como escape. Para ler a linha exatamente como veio, use `IFS=` (nada de separador, nada de espaço cortado) e `-r` (barra invertida é só uma barra):

```bash
texto='   C:\novo\teste   '
read linha <<< "$texto"
echo "[$linha]"
IFS= read -r linha <<< "$texto"
echo "[$linha]"
```

O `IFS=` colado antes do comando vale só para aquele `read`, e o resto do script continua com o separador normal. `IFS= read -r linha` é a forma de ler uma linha sem surpresas; você vai usar muito no capítulo de laços. Para perguntar algo no Terminal, `read -r -p "Seu nome: " nome` mostra o texto antes de esperar.
