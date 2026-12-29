## Quatro pinturas

O laboratório desta etapa tem quatro jeitos de pintar a mesma caixa, e vale passar por eles em ordem.

O **arame** é o que você já tinha: só as arestas. A **silhueta** preenche as faces visíveis com uma cor só, e o resultado decepciona: as três faces se fundem numa mancha de seis lados, e o volume some. Os **três tons fixos** resolvem com um truque de desenhista, o tampo claro, uma parede média e a outra escura. Funciona enquanto nada se mexe. Gire a luz e nada acontece, porque os tons foram escolhidos de antemão. A **luz calculada** é a pintura que responde.

A diferença entre a terceira e a quarta é a diferença entre decorar uma resposta e saber fazer a conta.

## Quanta luz uma face recebe

Segure uma folha de papel perto de uma lâmpada. De frente para a lâmpada ela fica clara. Incline a folha e ela escurece, porque o mesmo feixe de luz se espalha por uma área maior. De perfil, a luz passa de raspão e a folha não recebe nada.

O que manda é o ângulo entre duas setas: a normal da face, da etapa 8, e a direção que vai da face até a luz. Quando as duas coincidem, luz total. Em ângulo reto, nenhuma. A conta que vale 1 no primeiro caso e 0 no segundo já existe: é o produto escalar, desde que as duas setas tenham comprimento 1. Nessa condição ele é o **cosseno** do ângulo entre elas, o mesmo cosseno da etapa 4.

Corte o feixe com largura 1 e veja quanto da face ele cobre. De frente, cobre 1. Com a face inclinada num ângulo θ, cobre 1/cos θ: a 60°, 1 / 0,5 = 2. É a mesma luz sobre o dobro da área, e cada ponto recebe metade, que é o cosseno. A 30° o feixe cobre 1,15 e cada ponto recebe 87%. A 75° cobre 3,86 e sobram 26%. A 90° ele passa paralelo à face e não cobre nada.

```figure light-angle
O mesmo feixe de largura 1 cobre 1 dividido pelo cosseno: a 60 graus ele cobre 2, e cada ponto da face recebe metade.
```

Essa proporção é a **lei do cosseno de Lambert**, publicada por Johann Heinrich Lambert em 1760. Uma superfície que a obedece e parece igualmente clara vista de qualquer lado se chama **lambertiana**.

A conta usa uma direção de luz só para a cena inteira. Essa luz é **direcional**, como a do Sol: a fonte está tão longe que a direção é a mesma em todas as faces. A lâmpada perto do papel é uma luz **pontual**. A direção dela muda de face para face, `subtract(lampada, ponto)`, e a força cai com o quadrado da distância, porque a mesma luz atravessa esferas cada vez maiores: a 2 metros chega um quarto do que chega a 1 metro.

## Comprimento 1

A normal que `faceNormal` devolve não tem comprimento 1: o tamanho dela é a área da face. A direção da luz também chega com um comprimento qualquer. Sem cuidar disso, uma face maior ficaria mais clara só por ser maior, e os valores passariam de 1 com facilidade: `(0, 0, 40)` e `(0; 8,66; 5)` são as mesmas direções do exemplo acima e dão 200.

**Normalizar** é dividir cada componente pelo comprimento da seta. A direção fica igual e o comprimento vira 1:

```figure unit-length
Arraste a ponta da seta: a versão dela com comprimento 1 termina sempre no círculo de raio 1.
```

O terceiro caso, o de `[0, 0, 0]`, merece atenção. Uma seta de comprimento zero não aponta para lugar nenhum, e dividir por zero daria `NaN`, que contamina toda conta em que entra. A peça devolve a seta como veio, e a face fica só com a luz ambiente. Uma caixa de altura zero tem paredes assim.

## A parcela ambiente

Uma face de costas para a luz dá um cosseno negativo. Usar esse número escureceria a face além do preto, o que não existe. Corte em zero com `Math.max(0, cosseno)`.

Mesmo assim, zero é escuro demais. Num quarto de verdade a luz bate nas paredes e volta de todos os lados, e nenhum objeto fica completamente preto do lado da sombra. Simular isso custa caro. O atalho é uma parcela fixa que toda face recebe, a **luz ambiente**, e o resto fica para a luz direta:

```ts
const tone = ambient + (1 - ambient) * Math.max(0, cosine);
```

Com ambiente 0,2, uma face de frente fica com 0,2 + 0,8 × 1 = 1, uma face a 60° fica com 0,2 + 0,8 × 0,5 = 0,6, e uma de costas fica com 0,2. O tom nunca sai do intervalo entre a parcela ambiente e 1. Leve o controle a 1 no laboratório e todas as faces ficam iguais: a silhueta de novo. Leve a 0 e a sombra fica preta.

O tom multiplica cada canal da cor da peça: `(126, 151, 242)` com tom 0,6 vira `(76, 91, 145)`. O laboratório ainda clareia o resultado em 15%, só para o desenho não ficar apagado. É um ajuste de aparência, igual para todas as faces, e não faz parte da conta da luz.

Multiplicar a cor assim é um atalho, porque o número dela na tela não é proporcional à luz: metade da luz se escreve perto de 188, e não de 128. Um motor que quer a luz certa converte a cor para luz, multiplica e converte de volta, e o mesmo tom 0,6 daria `(99, 119, 193)`, mais claro. Multiplicar direto deixa perto de um terço da luz. Aqui fica o atalho, porque o que interessa é a diferença entre as faces.

## Girar a luz, girar a vista

Os dois últimos controles fazem perguntas diferentes.

Girar a luz com a vista parada muda os tons. As faces que você vê são as mesmas, e o tom mais claro passa de uma parede para a outra conforme a luz dá a volta. O tampo não muda, porque a luz gira em volta dele sem subir nem descer.

Girar a vista com a luz parada não muda tom nenhum. Cada face carrega o seu, e o que muda é quais faces aparecem: uma parede clara sai de cena e uma escura entra. Isso revela uma coisa sobre a conta. Nela entram a normal e a direção da luz, e as duas estão no mundo. O olho não aparece.

```figure lambert-orbit
Girar a vista não muda nenhum número da tabela, só quais faces aparecem. Girar a luz muda o tom das paredes e deixa o do tampo.
```

Deixar o olho de fora só está certo porque a superfície é fosca. Ela espalha a luz por igual para todos os lados, e quem olha de viés vê o mesmo tom de quem olha de frente. É a iluminação **difusa**, a do papel e do gesso. O brilho de um metal polido muda com a vista, a conta dele precisa também da direção do olho, e ele fica fora deste curso.

Há um terceiro caso, mexer na própria peça. Se ela gira, a normal gira junto, e a conta vale sem mudança. Se ela estica num eixo só, a normal não pode esticar do mesmo jeito. Uma rampa que desce no passo `(1, 0, −1)` tem normal `(1, 0, 1)`, e o produto das duas é 0, como tem de ser. Esticada 2 vezes em X, o passo vira `(2, 0, −1)`, e a normal esticada junto, `(2, 0, 1)`, dá 3: deixou de ser perpendicular. A certa é `(0,5; 0; 1)`. O projetor não cai nisso porque tira a normal dos cantos já no lugar final.

Um tom por face serve para caixas. Uma esfera feita de faces planas aparece em degraus, e há duas saídas: calcular o tom em cada canto e interpolar pela face, como Henri Gouraud propôs em 1971, ou interpolar a normal e calcular o tom em cada pixel, como Bui Tuong Phong publicou em 1975. A segunda é a que se usa hoje. E nada nesta conta sabe se há outra peça no caminho da luz: no laboratório a CPU não faz sombra na placa.

A separação entre a luz e a vista organiza a próxima etapa: a cena e a luz ficam no mundo, e a câmera é só um jeito de olhar para elas.
