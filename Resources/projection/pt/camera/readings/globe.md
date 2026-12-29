## Dois lugares, um pixel?

A etapa 5 terminou com um aviso: três números entram, dois saem, e pontos diferentes do mundo podem cair no mesmo ponto da tela. Num globo isso fica impossível de ignorar. Marque dois lugares no equador, A a 30° leste e B a 150° leste. No mapa eles ficam bem separados. Num globo visto de frente para Greenwich, onde cada um aparece? Faça a previsão antes de abrir a parte B.

Esta leitura acompanha as quatro partes de **Do mapa ao globo**, uma cena extra do percurso guiado. O botão do painel à direita abre a cena, e na etapa 10 ela aparece depois que você faz a aposta. Nenhuma das partes pede uma peça nova: entram `radians` e `direction` da etapa 4, `dot` da etapa 8, `sphere` e `cameraBasis` da etapa 10 e `lerp` da etapa 3.

## A · Do retângulo à esfera

O mapa mais simples põe a longitude λ para o lado e a latitude φ para cima, as duas em radianos, vezes uma escala:

```figure map-place
O mapa retangular: a longitude leva o lugar para o lado e a latitude para cima, as duas em radianos vezes a escala 50.
```

Com a escala 50 dessa cena, A fica 26,2 à direita do centro, porque 30° são 0,524 radiano, e B fica 130,9. Nesse mapa os meridianos são retas em pé, afastadas a mesma distância do equador até o polo. Na Terra eles se encontram nos polos, e esse é o erro que o globo vai corrigir.

Para isso cada lugar vira uma direção a partir do centro da esfera. Vista de lado, a latitude dá duas medidas: a altura, sen φ, e o raio do paralelo, cos φ. A 60° de latitude o paralelo tem metade do raio do equador. Vista de cima, a longitude gira em volta desse círculo menor:

```figure sphere-place
A esfera de lado e de cima: a latitude dá a altura e o raio do paralelo, e a longitude gira nesse raio.
```

O primeiro número aponta para onde Greenwich cruza o equador, o segundo para 90° leste e o terceiro para o polo norte. No polo o raio do paralelo é zero, e toda longitude dá o mesmo ponto.

O raio do paralelo também mede o erro do mapa retangular. Ele desenha todos os paralelos com a largura do equador, e o de latitude φ sai 1/cos φ vezes mais largo do que é: 1,15 a 30°, 2 a 60° e 5,76 a 80°. A 60°, um país aparece com o dobro da largura que tem. É a conta do feixe inclinado de **Um tom para cada face**.

## B · A esfera na tela

Ver o globo de frente é uma projeção ortográfica, e basta dizer quem olha. De frente para Greenwich, a direita do observador é `(0, 1, 0)`, o alto é `(0, 0, 1)` e a direção da esfera até ele é `(1, 0, 0)`:

```ts
const u = cx + R * dot(p, right);
const v = cy - R * dot(p, up);
const cosc = dot(p, toEye);
```

Com R = 100, o produto de A com a direita é 0,5, e A cai em (cx + 50; cy). O de B também é 0,5, e B cai no mesmo lugar. Dois lugares a 120° um do outro ocupam o mesmo pixel. O que os separa é o terceiro produto: +0,866 para A e −0,866 para B. Esse número é o cosseno do ângulo entre o lugar e o centro da vista.

```figure globe-orbit
Gire o globo: A e B dividem o mesmo pixel vistos de Greenwich ou do lado oposto, se separam em qualquer outra vista, e cosc diz quem está na frente.
```

Para olhar de outro ponto, com o centro da vista em `λ₀` e `φ₀`, os três vetores saem da mesma `cameraBasis` da placa, com um cuidado. O trio geográfico, Greenwich, leste e norte, é de mão direita, e o mundo desenhado da placa é de mão esquerda. O app troca as duas primeiras componentes, pondo o leste em X e Greenwich em Y, e com isso `cameraBasis(λ₀, φ₀)` devolve a direita, o alto e a frente de quem olha o globo. A frente vai do observador para a esfera, e `toEye` é ela com os três sinais trocados. Escrito por extenso, o terceiro produto é a fórmula que os livros de cartografia trazem pronta:

```figure two-places
A e B no equador: vistos de Greenwich eles caem no mesmo pixel, e o sinal de cosc diz qual está na frente. Gire a vista.
```

O inspetor mostra as duas contas, a dos vetores e a expandida, e elas dão o mesmo número em qualquer rotação.

## C · O lado de trás

Numa esfera, a normal em um ponto é a seta do centro até ele: o próprio `p`. Então `cosc` é o teste da etapa 8. Positivo, o lugar está virado para você. Negativo, está do outro lado e não é desenhado. Ligue e desligue a ocultação: A fica, B some.

A borda pede cuidado. Um lugar a 90° do centro da vista deveria dar zero, e depois de senos e cossenos chega como 0,00000000000000006, às vezes com sinal de menos. A regra é manter `cosc ≥ 0` depois de tratar como zero qualquer valor a menos de um bilionésimo dele. Sem isso os pontos da borda piscam ao girar. Um lugar a 90° cai exatamente sobre a borda. O antípoda, a 180°, cai no centro do disco com `cosc = −1`, escondido.

Não confunda este teste com o plano próximo da etapa 12. Aquele recorta o que tem profundidade menor que a distância mínima, inclusive pontos entre a câmera e o plano. Aqui tudo está diante dela, e B fica escondido pela própria esfera.

Com isso entram os paralelos, os meridianos e a nuvem de pontos. Os senos e cossenos de cada lugar não mudam e são calculados uma vez. A cada quadro muda só a base, calculada uma vez por quadro. O perfil mostra a esfera de lado, com a linha que separa as duas metades, e o inspetor continua mostrando as contas de um ponto mesmo depois que ele se esconde.

## D · Do mapa ao globo

A barra leva `t` de 0, o mapa, a 1, o globo, com a câmera parada. Para um lugar do lado da frente, a posição é `lerpPoint(plano, globo, t)`. Cada trajetória é uma reta, e o conjunto delas parece uma folha se enrolando. É uma mistura de posições, como na etapa 5, e não um giro.

O lado de trás precisa de uma decisão. A cena mostra duas, lado a lado. A mais simples, à esquerda, dá um prazo só a todo o hemisfério oculto: em `t = 0,01` os pontos de trás somem juntos. A outra, à direita, dá a cada lugar um prazo e um destino. O prazo é `1 + cosc`, que vale 1 na borda e 0 no antípoda. O destino é a borda do disco, a uma distância R do centro, na direção da posição plana.

```ts
const deadline = 1 + cosc;
if (t >= deadline) return null;
return lerpPoint(flat, rim, t / deadline);
```

Com `cosc = −0,5` o prazo é 0,5: em `t = 0,25` o lugar está no meio do caminho até a borda, e em `t = 0,5` some. Os lugares perto da borda somem por último, e a folha parece entrar por baixo do disco.

Os cuidados são os de sempre. Trate `t = 0` antes de tudo e mostre o mapa inteiro. Compare `t` com o prazo antes de dividir, e o antípoda, de prazo zero, nunca divide por zero. Limite `cosc` ao intervalo de −1 a 1. Um lugar cuja posição plana cai no centro não tem direção: use uma fixa. E a animação automática sai do tempo decorrido, como o ponto da etapa 3, para andar igual em qualquer tela e poder voltar.

## De volta à placa

Ao fechar o globo, a placa está como você deixou: a mesma câmera, o mesmo instante, o seu código. Três operações fizeram todo o trabalho aqui. Dois produtos escalares projetaram o ponto na tela. O sinal de um produto escalar decidiu o que aparece. E uma interpolação levou cada ponto de um lugar a outro. Antes de seguir para a etapa 11, responda: em que peças da placa cada uma das três já apareceu, e onde você acha que elas voltam até o sinal chegar à RAM?
