## Quatro pinturas

O laboratório desta etapa tem quatro jeitos de pintar a mesma caixa, e vale passar por eles em ordem.

O **arame** é o que você já tinha: só as arestas. A **silhueta** preenche as faces visíveis com uma cor só, e o resultado decepciona: as três faces se fundem numa mancha de seis lados, e o volume some. Os **três tons fixos** resolvem com um truque de desenhista, o tampo claro, uma parede média e a outra escura. Funciona enquanto nada se mexe. Gire a luz e nada acontece, porque os tons foram escolhidos de antemão. A **luz calculada** é a pintura que responde.

A diferença entre a terceira e a quarta é a diferença entre decorar uma resposta e saber fazer a conta.

## Quanta luz uma face recebe

Segure uma folha de papel perto de uma lâmpada. De frente para a lâmpada ela fica clara. Incline a folha e ela escurece, porque o mesmo feixe de luz se espalha por uma área maior. De perfil, a luz passa de raspão e a folha não recebe nada.

O que manda é o ângulo entre duas setas: a normal da face, da etapa 8, e a direção que vai da face até a luz. Quando as duas coincidem, luz total. Em ângulo reto, nenhuma. A conta que vale 1 no primeiro caso e 0 no segundo já existe: é o produto escalar, desde que as duas setas tenham comprimento 1. Nessa condição ele é o **cosseno** do ângulo entre elas, o mesmo cosseno da etapa 4.

```ts
dot([0, 0, 1], [0, 0, 1]);         // 1: de frente
dot([0, 0, 1], [0, 0.866025, 0.5]); // 0.5: a 60°
dot([0, 0, 1], [1, 0, 0]);         // 0: de raspão
```

## Comprimento 1

A normal que `faceNormal` devolve não tem comprimento 1: o tamanho dela é a área da face. A direção da luz também chega com um comprimento qualquer. Sem cuidar disso, uma face maior ficaria mais clara só por ser maior, e os valores passariam de 1 com facilidade: `(0, 0, 40)` e `(0; 8,66; 5)` são as mesmas direções do exemplo acima e dão 200.

**Normalizar** é dividir cada componente pelo comprimento da seta. A direção fica igual e o comprimento vira 1:

```ts
normalize([3, 0, 4]); // comprimento 5: [0.6, 0, 0.8]
normalize([0, 0, 0]); // sem direção: [0, 0, 0]
```

O segundo caso merece atenção. Uma seta de comprimento zero não aponta para lugar nenhum, e dividir por zero daria `NaN`, que contamina toda conta em que entra. A peça devolve a seta como veio, e a face fica só com a luz ambiente. Uma caixa de altura zero tem paredes assim.

## A parcela ambiente

Uma face de costas para a luz dá um cosseno negativo. Usar esse número escureceria a face além do preto, o que não existe. Corte em zero com `Math.max(0, cosseno)`.

Mesmo assim, zero é escuro demais. Num quarto de verdade a luz bate nas paredes e volta de todos os lados, e nenhum objeto fica completamente preto do lado da sombra. Simular isso custa caro. O atalho é uma parcela fixa que toda face recebe, a **luz ambiente**, e o resto fica para a luz direta:

```ts
const tone = ambient + (1 - ambient) * Math.max(0, cosine);
```

Com ambiente 0,2, uma face de frente fica com 0,2 + 0,8 × 1 = 1, uma face a 60° fica com 0,2 + 0,8 × 0,5 = 0,6, e uma de costas fica com 0,2. O tom nunca sai do intervalo entre a parcela ambiente e 1. Leve o controle a 1 no laboratório e todas as faces ficam iguais: a silhueta de novo. Leve a 0 e a sombra fica preta.

O tom multiplica cada canal da cor da peça: `(126, 151, 242)` com tom 0,6 vira `(76, 91, 145)`. O laboratório ainda clareia o resultado em 15%, só para o desenho não ficar apagado. É um ajuste de aparência, igual para todas as faces, e não faz parte da conta da luz.

## Girar a luz, girar a vista

Os dois últimos controles fazem perguntas diferentes.

Girar a luz com a vista parada muda os tons. As faces que você vê são as mesmas, e o tom mais claro passa de uma parede para a outra conforme a luz dá a volta. O tampo não muda, porque a luz gira em volta dele sem subir nem descer.

Girar a vista com a luz parada não muda tom nenhum. Cada face carrega o seu, e o que muda é quais faces aparecem: uma parede clara sai de cena e uma escura entra. Isso revela uma coisa sobre a conta. Nela entram a normal e a direção da luz, e as duas estão no mundo. O olho não aparece. Esse modelo, em que o tom não depende de onde se olha, é a iluminação **difusa**, a de superfícies foscas como papel e gesso. O brilho de um metal polido depende do olho, e fica fora deste curso.

A mesma separação organiza a próxima etapa: a cena e a luz ficam no mundo, e a câmera é só um jeito de olhar para elas.
