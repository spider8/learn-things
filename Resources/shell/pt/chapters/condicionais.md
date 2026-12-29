## if olha o código de saída

O `if` do shell não avalia uma expressão: ele **roda um comando** e olha o código de saída. Zero, o sucesso, leva ao `then`; qualquer outro número leva ao `else`, se houver um. O bloco termina com `fi`, o `if` de trás para a frente.

```bash
if grep -q ,Norte, vendas.csv; then
  echo "Houve vendas no Norte."
fi
if grep -q ,Leste, vendas.csv; then
  echo "Houve vendas no Leste."
else
  echo "Nenhuma venda no Leste."
fi
```

O `-q` deixa o `grep` quieto: ele não imprime as linhas que achou, só responde pelo código de saída, 0 quando acha e 1 quando não acha. Qualquer comando serve no lugar dele, e um `!` na frente inverte a resposta:

```bash
if ! grep -q DEBUG app.log; then
  echo "Nenhuma linha de DEBUG no log."
fi
```

## test e [ ]

Para comparar valores, existe um comando feito só para responder com o código de saída: o `test`, que também se chama `[`. O `]` do fim é o último argumento dele, e por isso os colchetes precisam de espaço dos dois lados, como qualquer argumento.

Ele sabe perguntar sobre arquivos: `-e` (existe), `-f` (é um arquivo comum), `-d` (é uma pasta) e `-s` (existe e não está vazio). Aqui, `vazio.txt` é um arquivo sem nada dentro, que o `touch` da primeira linha cria:

```bash
touch vazio.txt
arquivo=notas.txt
if [ -f "$arquivo" ]; then echo "$arquivo é um arquivo"; fi
if [ -d /tmp ]; then echo "/tmp é uma pasta"; fi
if [ -s vazio.txt ]; then echo "vazio.txt tem conteúdo"; else echo "vazio.txt está vazio"; fi
```

Com texto, `=` e `!=` comparam igualdade, e `-z` e `-n` perguntam se o texto é vazio ou não. Com números inteiros, os operadores são palavras: `-eq` (igual), `-ne` (diferente), `-lt` (menor), `-le` (menor ou igual), `-gt` (maior) e `-ge` (maior ou igual). A diferença importa:

```bash
quantidade=08
if [ "$quantidade" = 8 ]; then echo "texto igual"; else echo "texto diferente"; fi
if [ "$quantidade" -eq 8 ]; then echo "número igual"; fi
```

Como texto, `08` e `8` são diferentes; como número, são iguais. E um `-eq` com algo que não é número dá o erro `integer expression expected`.

Dentro de `[ ]`, as aspas em volta das variáveis são obrigatórias. O `[` é um comando comum, e a variável sem aspas passa pela divisão em palavras antes de chegar a ele. Vazia, ela some, e o `[` recebe uma comparação faltando um lado:

```bash,erro:unary operator expected
resposta=
if [ $resposta = s ]; then echo "sim"; fi
if [ "$resposta" = s ]; then echo "sim"; else echo "não respondeu sim"; fi
if [ -z "$resposta" ]; then echo "a resposta está vazia"; fi
```

Com espaços no valor, acontece o contrário: sobram palavras, e o erro é `too many arguments`.

O defeito mais perigoso é o que não reclama. O `[` escolhe o que fazer pelo **número** de argumentos que recebeu, sem contar o `]`. Com nenhum, a resposta é falso. Com um, é verdadeiro se ele não for vazio. Com dois, o primeiro é o operador, como `-n` ou `-f`, e o segundo é o valor. Com três, o do meio é a comparação. Veja o que isso faz com um `-n` sem aspas:

```bash
resposta=
[ -n $resposta ]; echo "sem aspas: $?"
[ -n "$resposta" ]; echo "com aspas: $?"
```

A variável vazia sumiu, e sobrou `[ -n ]`: um argumento só, de duas letras, que não é vazio. O teste que devia perguntar "tem algum texto?" respondeu que sim, sem erro nenhum. Com as aspas, o valor vazio continua sendo um argumento, o `[` recebe dois e a resposta sai certa.

```figure test-arguments
O que o [ recebe em cada caso. O erro mais perigoso é o que não reclama: [ -n $r ] com r vazia.
```

## [[ ]], o teste do bash

O bash tem uma versão própria do teste, `[[ ]]`, que é parte da linguagem e não um comando. Ali dentro as variáveis não passam pela divisão em palavras nem pelo glob, então a falta de aspas não quebra nada. Em troca, o `==` aceita um padrão do lado direito, como os de nomes de arquivo:

```bash
arquivo="minhas férias.jpg"
if [[ $arquivo == *.jpg ]]; then echo "é uma imagem"; fi
if [[ $arquivo == "*.jpg" ]]; then echo "chama *.jpg"; else echo "com aspas, o * é só um asterisco"; fi
```

O `=~` compara com uma expressão regular, e os pedaços entre parênteses ficam em `BASH_REMATCH`. Guarde a expressão numa variável e use a variável sem aspas: escrita direto entre aspas, ela é comparada como texto comum.

```bash
data=2026-11-02
formato='^([0-9]{4})-([0-9]{2})-([0-9]{2})$'
if [[ $data =~ $formato ]]; then
  echo "ano ${BASH_REMATCH[1]}, mês ${BASH_REMATCH[2]}"
fi
```

Dentro de `[[ ]]`, `<` e `>` comparam texto em ordem alfabética, e não números: `10` vem antes de `9`, porque `1` vem antes de `9`. O `[[ ]]` existe no bash, no zsh e no ksh, mas não no `sh` mínimo de alguns sistemas, como o `dash` do Debian.

## Números com (( ))

Para contas e comparações de números, o bash tem `(( ))`, a mesma aritmética do `$(( ))`, usada como comando. Os nomes dispensam o `$`, e os operadores são os da matemática: `<`, `<=`, `>`, `>=`, `==` e `!=`. O código de saída é 0 quando o resultado é verdadeiro (diferente de zero):

```bash
total=191
meta=150
if (( total > meta )); then
  echo "Meta batida, com $((total - meta)) de folga."
fi
if (( total % 2 == 1 )); then echo "$total é ímpar"; fi
```

Um número que começa com zero é a armadilha daqui: nas contas, o bash o lê em base 8. `070` vale 56, e `08` dá `value too great for base`, porque 8 não é dígito dessa base. Quando o número vem de fora, como o mês de uma data, `10#$mes` força a base 10: `(( 10#$mes > 6 ))`.

O `-eq` e os outros operadores de número, dentro de `[[ ]]`, também fazem conta com os dois lados, e isso surpreende:

```bash
valor=abc
[[ $valor -eq 0 ]]; echo "[[ ]]: $?"
```

O texto `abc` passou por zero. Numa conta, uma palavra é o nome de uma variável, e uma que não existe vale 0. O `[ ]` recusaria com `integer expression expected`. Pior do que a resposta errada é que o bash **avalia** o que está na conta, e um valor que veio de fora pode trazer um comando escondido, como o capítulo de funções mostra. Antes de fazer conta com um valor que você não escreveu, confira que ele só tem dígitos: `[[ $valor =~ $numero ]]`, com `numero='^[0-9]+$'`.

Prefira `(( ))` para números e `[[ ]]` ou `[ ]` para texto e arquivos. Assim cada comparação diz, pela forma, que tipo de valor ela espera.

## && e ||

Entre dois comandos, `&&` roda o segundo só se o primeiro deu certo, e `||` só se o primeiro falhou. São um `if` curto, muito usado para garantir que algo exista ou para desistir cedo:

```bash
[ -d relatorios ] || mkdir relatorios
cd relatorios || exit 1
echo "agora em $(basename "$PWD")"
```

O `cd relatorios || exit 1` é um hábito que vale a pena: se a pasta não existir, o script para ali, em vez de continuar e criar ou apagar arquivos no lugar errado.

Os dois têm a mesma força, e o bash os lê da esquerda para a direita. `a && b || c` é `(a && b) || c`: o `||` olha o código do que veio antes, seja de quem for. Por isso essa linha não é um `if` com `else`. O `c` roda quando o `a` falha, mas também quando o `b` falha:

```bash
arquivo=notas.txt
[ -f "$arquivo" ] && grep -q zelia "$arquivo" || echo "$arquivo não existe"
```

O arquivo existe; quem falhou foi o `grep`, que não achou `zelia`, e a mensagem saiu errada. Quando há um `else` de verdade, escreva o `if`.

```figure and-or-chain
A && B || C não é um if com else: quando A dá certo e B falha, o C roda também.
```

Você também vai encontrar `-a` e `-o` dentro do `[ ]`, no papel de "e" e "ou". O próprio padrão do shell os dá por obsoletos, porque com valores estranhos a leitura fica ambígua. Escreva dois testes: `[ -f "$a" ] && [ -f "$b" ]`.

## elif e case

Para mais de dois caminhos, o `elif` encadeia testes, e só o primeiro que der certo roda:

```bash
uso=86
if (( uso >= 90 )); then
  echo "crítico: disco em $uso%"
elif (( uso >= 80 )); then
  echo "aviso: disco em $uso%"
else
  echo "ok"
fi
```

Quando todos os testes comparam a mesma variável com textos, o `case` fica mais limpo. Cada ramo é um padrão (os mesmos de nomes de arquivo), o `|` separa alternativas, e o `;;` fecha o ramo. O `*` no fim pega o que sobrou:

```bash
arquivo=relatorio.CSV
case $arquivo in
  *.csv | *.CSV) echo "planilha" ;;
  *.txt | *.md) echo "texto" ;;
  *.jpg | *.png) echo "imagem" ;;
  *) echo "tipo desconhecido" ;;
esac
```

O `case` testa os padrões em ordem e para no primeiro que casa, como o `elif`. Ele fecha com `esac`, o `case` ao contrário.
