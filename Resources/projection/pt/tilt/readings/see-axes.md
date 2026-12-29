## Três direções, duas dimensões

Até aqui o desenho foi plano: um ponto, um segmento, um ponto andando. O mundo que a placa do fim do curso ocupa tem três direções. Duas ficam no chão, X e Y, e a terceira é a altura, Z. A tela continua com as duas de sempre.

Não há como mostrar três direções perpendiculares numa folha sem entortar alguma coisa. O truque mais antigo dos desenhistas é escolher três setas na tela, uma para cada eixo, e combinar que andar no mundo ao longo de X é andar na tela ao longo da seta de X. A pergunta desta etapa é para onde essas três setas apontam.

## Por que 30°

Z é a altura, então a seta dele aponta para cima. Para os eixos do chão sobram muitas escolhas, e a etapa 4 do percurso guiado deixa você passear por elas. Com 0° os dois ficam deitados na mesma linha, e o chão vira um risco. Com 60° eles quase se fecham embaixo de Z. No meio do caminho há um ângulo em que as três setas ficam igualmente afastadas.

Uma volta inteira tem 360°. Três vãos iguais medem 120°. Saindo de Z e girando 120°, a seta de X fica 30° abaixo da horizontal, descendo para a direita. Mais 120° e a seta de Y fica 30° abaixo da horizontal do outro lado, descendo para a esquerda. Mais 120° e você está de volta em Z.

Os ângulos da tela são medidos a partir da direção "para a direita", e crescem girando para baixo, porque é para baixo que o segundo número da tela cresce. Nessa medida, X fica a 30°, Y a 150° e Z a −90°.

## Um triângulo cortado ao meio

Um passo de comprimento 1 ao longo da seta de X anda quanto para a direita e quanto para baixo? Dá para descobrir com um desenho.

Pegue um triângulo de três lados iguais, com lado 2. Os três ângulos dele medem 60°. Corte-o ao meio com uma linha do canto de cima até o meio da base. Cada metade é um triângulo com um ângulo reto, um de 60° e um de 30°, que é a metade do ângulo de cima. O lado inclinado continua medindo 2. A base foi cortada ao meio e mede 1. O corte, pelo teorema de Pitágoras, mede a raiz de 2² − 1² = 3, cerca de 1,732.

Deite essa metade com o ângulo de 30° na origem: o lado inclinado é o passo, o lado de comprimento √3 é quanto ele anda para o lado e o lado de comprimento 1 é quanto ele desce. Para um passo de comprimento 1 em vez de 2, divida tudo por 2: √3/2 para o lado, cerca de 0,866, e 1/2 para baixo.

## Seno e cosseno

Esses dois números têm nome. Para um ângulo qualquer, o **cosseno** é quanto um passo de comprimento 1 anda ao longo da direção de referência, e o **seno** é quanto ele anda na perpendicular. Em 30°, o cosseno é √3/2 e o seno é 1/2. A peça `direction` devolve os dois juntos:

```figure unit-direction
Um passo de comprimento 1 em qualquer ângulo: o cosseno é quanto ele anda para o lado e o seno é quanto ele desce. Arraste a seta ou escolha um eixo.
```

Repare na simetria entre X e Y: os dois descem a mesma coisa e andam para lados opostos. A etapa seguinte depende disso. E todo resultado tem comprimento 1, em qualquer ângulo, porque o seno e o cosseno são os dois lados menores de um triângulo cujo lado maior mede 1. Escrito com Pitágoras: cosseno ao quadrado mais seno ao quadrado dá 1. Em 30°, 0,75 + 0,25 = 1.

## Graus e radianos

`Math.cos` e `Math.sin` não recebem graus. Eles medem o ângulo pelo comprimento do arco que ele recorta num círculo de raio 1: os **radianos**. A volta inteira desse círculo mede 2π, então meia volta, 180°, é π. A conversão é uma regra de três:

```ts
function radians(degrees: number): number {
  return (degrees * Math.PI) / 180;
}
```

Trinta graus são π/6, cerca de 0,5236. Esquecer a conversão é um erro que não avisa: `Math.cos(30)` devolve 0,154, o cosseno de 30 radianos, quase cinco voltas, e a seta de X sai apontando quase reto para cima. Por isso vale um hábito: os controles do percurso guiado mostram graus, que é como as pessoas pensam, e cada peça diz no enunciado qual unidade espera. Na dúvida, o nome do parâmetro avisa: `degrees` são graus.

## Onde isso volta

A etapa 5 multiplica as três direções pelas coordenadas de um ponto e soma. Antes da câmera, a leitura **Girar um ponto** usa o seno e o cosseno para girar qualquer coisa: um ponto é x passos numa seta e y passos noutra, e girar o ponto é girar as duas setas. A câmera da etapa 10 troca as três setas fixas por direções calculadas com senos e cossenos de dois ângulos. O campo de visão da etapa 11 chega em radianos. E no globo a mesma ideia ganha um segundo ângulo: a latitude dá a altura e o raio do paralelo, e a longitude gira em volta dele.
