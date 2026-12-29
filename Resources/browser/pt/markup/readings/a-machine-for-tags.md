## Cortar por `<` e `>` não basta

O tokenizador recebe os caracteres de uma página e devolve uma lista de **tokens**, os pedaços que querem dizer alguma coisa: uma tag de início com os atributos dela, uma tag de fim, um trecho de texto, um comentário ou o doctype. A primeira ideia de quase todo mundo é uma expressão regular. Uma tag seria um `<`, tudo o que não é `>`, e um `>`:

```ts
const tag = /<[^>]+>/g;
```

Ela erra em páginas comuns. Em `<a title="a > b">` ela para no `>` que está dentro das aspas e devolve `<a title="a >`. Em `<script>if (a<b) f()</script>` ela acha uma tag que ninguém escreveu, `<b) f()</script>`, e engole o fim do script. Dá para consertar a expressão para as aspas, depois para os comentários, depois para os scripts, e cada conserto é um jeito de lembrar a mesma coisa: **onde se está**. O caractere `>` não tem um significado só. Ele fecha uma tag ou é parte de um valor, conforme o que veio antes.

## Um estado, um caractere, o próximo estado

A especificação do HTML guarda essa lembrança de forma explícita. Ela descreve o tokenizador como uma **máquina de estados**: um conjunto de situações possíveis, os **estados**, e uma regra para cada par de estado e caractere. A máquina está sempre em um estado só. Ela lê um caractere, a regra do par diz o que fazer com ele e qual é o próximo estado, e isso se repete até a página acabar.

A especificação tem 84 estados. A figura junta os que fazem trabalhos parecidos, e doze bastam para ler qualquer página deste curso. O primeiro exemplo tem um atributo sem aspas e um `<` que não abre nada:

```figure tokenizer-states
A máquina lê um caractere, olha em que estado está e decide: guardar, soltar um token ou mudar de estado. No `<3` do primeiro exemplo, ela muda de ideia sem que a leitura volte atrás.
```

Três momentos desse exemplo valem para todos os outros.

**Nada se decide cedo.** Depois do primeiro `<`, a máquina ainda não sabe se aquilo é uma tag. Ela só muda de estado, e é o caractere seguinte que responde: um `p` diz que sim, e abre um nome.

**O token sai inteiro.** O valor `big` não tem aspas, e por isso termina num espaço ou num `>`. É nesse `>` que `<p class="big">` sai, com o nome e o atributo que vinham sendo montados. Até ali, o construtor da árvore não viu nada.

**O mesmo caractere pode ser lido duas vezes.** Uma tag só começa com uma letra, e em `<3` vem um algarismo. A especificação dá nome ao erro, `invalid-first-character-of-tag-name`, e diz o que fazer: o `<` era texto, e o `3` tem de ser lido de novo, agora no estado "dados". Isso se chama **reconsumir** o caractere. A posição na página não anda, só o estado muda, e a página termina com dois tokens, `<p class="big">` e `"a<3"`. É por isso que `1 < 2` aparece direito numa página que esqueceu o `&lt;`.

## Dentro de um `style`, nada é tag

O CSS e o JavaScript usam `<`, `>` e `&` para os fins deles. Por isso a tag de início de um `style` ou de um `script` leva a máquina a um estado à parte, o **texto bruto**, e ali só uma sequência encerra o texto: `</`, o nome do mesmo elemento em maiúsculas ou minúsculas, e um espaço, uma `/` ou um `>`. Em `<style>p{}</b></style>`, o `</b>` é texto e o `</style>` é a tag de fim. Um `</stylex>` também seria texto.

Quem programa para a web esbarra nessa regra por outro lado. Um script não pode conter `</script>` nem dentro de uma string, porque o tokenizador lê a página antes de o JavaScript existir e termina o script ali. O conserto de sempre é escrever `<\/script>`, que para o JavaScript é a mesma string e para o HTML não é uma tag de fim.

`title` e `textarea` funcionam do mesmo jeito, com uma diferença: as referências de caractere valem dentro deles. Um título pode mostrar `<b>` como está escrito e ainda escrever `&amp;` para ter um `&`.

## Um `&` que às vezes é só um `&`

Se `<p>` abre um parágrafo, como mostrar esses três caracteres num texto? Com uma **referência de caractere**: um `&`, um nome ou um número, e um `;`. `&lt;` vale `<`, e `&amp;` vale o próprio `&`. O número é o **ponto de código**, a posição que o Unicode dá a cada caractere. O de `A` é 65, e assim `&#65;` é um `A`. Com um `x`, o número está em **hexadecimal**, a base 16, em que os dígitos vão de `0` a `9` e de `a` a `f`: `&#x41;` é 4 × 16 + 1 = 65, o mesmo `A`.

Nem todo número é um caractere. O maior ponto de código é `0x10FFFF`, e a faixa de `0xD800` a `0xDFFF` é dos **substitutos**, as duas metades com que uma string do JavaScript guarda um caractere acima de `0xFFFF`. Um 0, um número grande demais ou um substituto viram o caractere de substituição, `0xFFFD`, aquele losango com uma interrogação. A faixa de `0x80` a `0x9F` é um caso à parte: páginas antigas usavam esses números com o sentido que tinham no Windows, e um navegador lê `&#x80;` como `€`. O curso deixa essa tabela de fora: na figura e na peça, o número vale o caractere de controle que o Unicode põe ali.

As páginas antigas esqueciam o `;`, e os navegadores aceitavam. A especificação manteve o costume para 106 nomes, os **antigos**, e escolhe sempre o mais longo que couber: `&copyx` é `©x`. A lista inteira passa de 2.000 nomes, e a figura e a peça conhecem dez deles; um nome de fora, como `&eacute;`, fica como texto. Só que `&copy=` também aparece em endereços. Em `<a href="?a=1&copy=2">`, trocar o `&copy` por `©` quebraria o link. Aí a regra olha o estado: num valor de atributo, um nome antigo sem `;` seguido de uma letra, um algarismo ou `=` fica como está. No texto, os mesmos caracteres `?a=1&copy=2` viram `?a=1©=2`. O segundo exemplo da figura mostra a máquina guardando as letras do nome, vendo o `=` e devolvendo tudo ao valor.

## A página pode acabar em qualquer estado

O fim da página também é uma entrada, e cada estado tem uma resposta para ele. O texto sai como está. Um comentário aberto sai com o que tinha. Uma tag pela metade é descartada: `<p>a<b` dá `<p>` e `"a"`, e o `<b` some. Uma página cortada no meio da transmissão ainda aparece, sem o pedaço da tag que não chegou.

O custo é um passo por caractere, mais um para cada caractere lido de novo. A página inicial do site de bolso tem 2.973 caracteres, e a máquina da figura a lê em 2.973 passos. Nada na regra depende de quanto falta para o fim: no máximo ela olha alguns caracteres à frente, para reconhecer um `<!--`, um `<!doctype` ou o nome de uma tag de fim. Por isso o tokenizador trabalha com a página ainda chegando pela rede. Quando os bytes acabam, ele guarda o estado e a posição, e continua dali quando chegam mais.

O que sai daqui é uma lista plana. Ela diz que há um `<b>`, um texto e um `</b>`, e não diz que o texto está dentro do `b`. Quem está dentro de quem é a pergunta do próximo capítulo.
