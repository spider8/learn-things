# Verbo e objeto
summary: Por que d + w é uma frase, como N operadores e M movimentos dão N × M comandos, como as teclas viram um comando, e como as peças desta parte se encaixam.

## Comandos como frases

Leia `d2w` em voz alta: apagar duas palavras. `ci"`: mudar dentro das aspas. `yap`: copiar um parágrafo. O modo Normal do Vim é uma linguagem pequena, e os comandos dele são frases com uma gramática fixa:

```figure command-sentence
Três comandos lidos como frases. As contagens se multiplicam: 2 × 3 são seis palavras.
```

Os verbos são os **operadores**: `d` para apagar, `c` para mudar, `y` para copiar. O Vim tem mais uma dúzia, como `>` para recuar e `gu` para minúsculas; este curso fica com os três que mais importam. Os substantivos são os **movimentos**, que dizem "do cursor até lá", e os **objetos de texto**, que dizem "esta coisa em volta do cursor".

## A multiplicação

A gramática é o motivo de o Vim ter tantos comandos e tão pouco para aprender. Cada operador funciona com cada movimento e cada objeto:

```figure verb-noun
Escolha uma casa para ler o comando que ela forma.
```

Aprenda um movimento novo e você tem três comandos novos; escreva um operador novo e todo movimento que você conhece funciona com ele. O código funciona do mesmo jeito. Com a parte 3 pronta, acrescentar o `gu` pediria uma função e as duas teclas no leitor de comandos, e ele funcionaria na hora com `w`, `$`, `i"` e todo o resto.

## Uma tecla de cada vez

O editor não recebe `2d3w`. Ele recebe `2`, e precisa decidir na hora se isso já é um comando. A cada tecla, o leitor da peça 11 lê de novo todas as que estão esperando, desde a primeira, e dá uma de quatro respostas. `pending`: ainda falta coisa. `done`: o comando está inteiro. `cancel`: veio um `<Esc>`. `invalid`: nenhum comando começa assim.

```figure command-reader
O leitor de comandos a cada tecla: a casa que ela ocupa e a resposta.
```

Reler tudo parece desperdício, e é o que deixa o leitor simples. A resposta depende só das teclas, então não há um meio do caminho para guardar entre uma e outra, nem para esquecer de limpar. Um comando tem meia dúzia de teclas, e ler seis de novo não custa nada que se perceba.

O `0` depende do que veio antes. Depois de um dígito ele continua a contagem, e `10j` desce dez linhas. Sem dígito antes ele é o movimento até a coluna 0, e `d0` apaga até o começo da linha. As duas leituras nunca disputam, porque nenhuma contagem começa com zero.

As contagens de `2d3w` se multiplicam porque cada uma conta uma coisa. `3w` são três palavras, e o `2` manda apagar isso duas vezes: seis palavras. Se elas se somassem, `2d3w` apagaria cinco, e a frase não diria o que parece dizer.

## Como um comando roda

As peças desta parte dividem um comando em passos, e o editor os roda em ordem:

```figure command-pipeline
Um comando passando pelas peças, com o que cada uma entrega à seguinte. As posições são linha:coluna.
```

Sem operador, um movimento só move o cursor, e os passos do trecho são pulados. É por isso que os movimentos da parte 2 já funcionam, e que funcionam com o `d` assim que as peças desta parte funcionam.

## Do que cada peça cuida

- **words** (9) e **find** (10) são os movimentos que andam pelo conteúdo: por palavras, até um caractere, até o par de um parêntese. Junto com os movimentos de cursor da parte 2, são todos os movimentos do curso, e o próximo capítulo mostra como eles andam.
- **grammar** (11) lê as teclas num comando, e assim `2d3w` chega como um comando só com contagem seis.
- **ranges** (12) transforma um movimento no texto em que um operador trabalha, com as regras do capítulo Onde um comando termina.
- **operators** (13) muda o texto e enche o registrador, e cola de volta com `p`.
- **textobjects** (14) acha os substantivos que não são movimentos: palavras, aspas, parênteses, parágrafos. O próximo capítulo também é dela.

## Por que traduzir o código do Vim

Os movimentos e objetos desta parte são traduções próximas das funções do `textobject.c` e do `normal.c` do Vim, com a mesma estrutura e os mesmos valores de retorno. É uma escolha. Um movimento de palavra escrito a partir da descrição funcionaria em texto comum e seria diferente do Vim nas bordas: a última palavra do arquivo, uma linha vazia, uma contagem maior que o que sobra. Na última palavra do texto, por exemplo, o `w` não tem próxima palavra para alcançar, e mesmo assim dá certo: leva o cursor ao último caractere. Só ali um outro `w` falha. Nenhuma descrição do `w` em uma frase diz isso. Traduzir o código, e conferir a tradução com mais de 60 mil casos que o Vim de verdade rodou, é como o editor deste curso se comporta como o Vim nas bordas também. Os testes das peças levam uma amostra deles, perto de dois mil.

Quando um teste falha, o passo antes dele mostra a tela do primeiro caso em que a sua peça e o Vim discordam: o texto, as teclas, e onde cada um deixou o cursor.

## Experimente

No Editor de bolso, digite `d` e olhe o painel: o editor espera um substantivo. Digite `iw` e a palavra vai para o registrador. Depois tente o mesmo substantivo com outros verbos: `ciw` e uma palavra nova, `yiw` e `P`.
