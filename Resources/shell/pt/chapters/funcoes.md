## Declarar e chamar

Uma função é um nome para um bloco de comandos. Você declara com o nome, um par de parênteses vazios e o bloco entre chaves; depois chama pelo nome, como se fosse um comando qualquer:

```bash
saudar() {
  echo "Olá, $1!"
}
saudar Ana
saudar "Bruno Lima"
```

Os parênteses ficam sempre vazios: eles só dizem ao bash que aquilo é uma função. Os argumentos vão na chamada, separados por espaço, e chegam do mesmo jeito que chegam a um script. Você também vai ver a forma `function saudar { ... }`, que é do bash e do ksh; a forma com `()` funciona em qualquer shell.

O bash lê o script de cima para baixo e só conhece a função depois de passar pela declaração. Chamar antes dá o mesmo erro de um comando que não existe:

```bash,erro:command not found
relatorio
relatorio() { echo "relatório pronto"; }
relatorio
```

Por isso as funções ficam no começo do script, e o trabalho em si vem depois delas. Na forma de uma linha só, o `;` antes do `}` é obrigatório.

## Os argumentos da função

Dentro da função, `$1`, `$2`, `$#` e `"$@"` são os argumentos **da chamada**, e não os do script. Os do script voltam a valer quando a função termina:

```bash
set -- relatorio.csv 10
mostrar() {
  echo "a função recebeu $#:"
  printf '  [%s]\n' "$@"
}
mostrar "minhas férias.jpg" notas.txt
echo "o script continua com $#: $*"
```

Tudo o que você viu no capítulo de argumentos vale aqui: `shift`, `${1:-padrão}` e, principalmente, `"$@"` com aspas para repassar os argumentos intactos. Quando a função precisa dos argumentos do script, passe-os na chamada: `processar "$@"`.

## Variáveis locais

Uma variável criada dentro da função é, por padrão, do script inteiro. Se o script já tinha uma variável com o mesmo nome, a função passa por cima dela:

```bash
total=100
somar() {
  total=0
  for n in "$@"; do total=$((total + n)); done
  echo "soma: $total"
}
somar 1 2 3
echo "o total do script virou $total"
```

`local` cria a variável só para aquela chamada. Ela some quando a função termina, e a de fora fica como estava:

```bash
total=100
somar() {
  local n total=0
  for n in "$@"; do total=$((total + n)); done
  echo "soma: $total"
}
somar 1 2 3
echo "o total do script continua $total"
```

Repare que o `n` do `for` também entrou no `local`. A variável de um laço é uma variável como outra qualquer, e um `for i` dentro de uma função estraga o `for i` de quem a chamou. Ponha em `local` toda variável que a função cria, e assim ela não depende do que existe fora dela.

## Devolver texto, devolver código

Uma função não tem `return valor` como em outras linguagens. Ela tem duas saídas, e cada uma serve para uma coisa. Para devolver um **texto**, a função imprime e quem chama captura com `$( )`, como faria com qualquer comando:

```bash
media() {
  awk -v a="$1" -v b="$2" -v c="$3" 'BEGIN { printf "%.1f\n", (a + b + c) / 3 }'
}
resultado=$(media 8.5 7.0 9.0)
echo "média da Ana: $resultado"
```

Tudo o que a função imprime entra no `$( )`. Uma mensagem de progresso no meio do caminho acaba no resultado; mande essas mensagens para a saída de erro, com `>&2`, e o resultado fica limpo.

O `$( )` roda a função numa cópia do shell, como o `while` depois de um `|` no capítulo de laços. O que ela mudar em variáveis do script se perde junto com a cópia.

Para devolver **sucesso ou falha**, use o código de saída. `return` termina a função com o número que você der, de 0 a 255; sem número, ou sem `return`, a função devolve o código do último comando que rodou:

```bash
porta_valida() {
  if (( $1 < 1 || $1 > 65535 )); then
    return 1
  fi
  return 0
}
porta_valida 8080; echo "8080: $?"
porta_valida 70000; echo "70000: $?"
```

O `return` só aceita números. `return "$texto"` dá o erro `numeric argument required`, e um número acima de 255 dá a volta: `return 300` devolve 44.

## Funções que respondem sim ou não

Como o `if` roda um comando e olha o código, uma função que devolve 0 ou 1 entra direto no `if`, sem `[ ]` nem comparação. Dê a ela um nome que leia como uma pergunta:

```bash
e_numero() {
  local formato='^[0-9]+$'
  [[ $1 =~ $formato ]]
}
for valor in 42 4.2 abc ""; do
  if e_numero "$valor"; then
    echo "[$valor] é um número"
  else
    echo "[$valor] não é"
  fi
done
```

A função não tem `return`: o código dela é o do `[[ ]]`, o último comando. O mesmo vale para um `grep -q`. Esta função responde se um usuário existe em `usuarios.txt`, e funciona com `&&` e `||` como qualquer comando:

```bash
usuario_existe() {
  grep -q "^$1:" usuarios.txt
}
usuario_existe ana && echo "ana existe"
usuario_existe zelia || echo "zelia não existe"
```

O `^` e o `:` em volta do nome fazem o `grep` comparar o login inteiro, no começo da linha: sem eles, `ana` também acharia `mariana`.

## Uma função para desistir

Todo script que valida alguma coisa repete o mesmo par de linhas: escrever a queixa na saída de erro e sair com um código. Uma função curta resolve, e o nome mais comum para ela é `die` ou `erro`:

```bash,falha
erro() {
  echo "erro: $*" >&2
  exit 1
}
[ -f notas.txt ] || erro "notas.txt não existe"
[ -f precos.txt ] || erro "precos.txt não existe"
echo "esta linha não roda"
```

O `exit` dentro de uma função encerra o script inteiro, e não só a função; é isso que a torna útil aqui. O `$*` junta os argumentos num texto só, então a mensagem pode vir sem aspas ou em vários pedaços.

A exceção é a função rodando numa cópia do shell: dentro de `$( )` ou depois de um `|`, o `exit` encerra só a cópia, e o script segue em frente. Chame a `erro` direto no script, e não de dentro de uma função cuja saída você está capturando.
