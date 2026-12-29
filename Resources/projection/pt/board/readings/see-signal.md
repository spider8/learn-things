## A cena inteira

Olhe para a placa e conte o que é seu. A placa verde é uma caixa larga e baixa. A CPU é uma caixa em cima dela, e a RAM é outra, com os módulos em cima, como caixas menores. Cada canto passou por `toCamera`, pelo recorte e por uma das duas projeções. As faces de costas foram descartadas pelo sinal de um produto escalar, as peças foram pintadas da mais distante à mais próxima, e o tom de cada face saiu de `shade`. Se as doze peças anteriores já passaram nos testes, não sobrou nenhuma de referência no caminho.

Falta uma coisa se mexer. Um sinal vai sair da CPU, correr por uma trilha até a RAM, acendê-la e voltar. E ele precisa fazer isso direito mesmo com você girando a câmera, pausando e voltando o tempo.

## Uma rota no mundo

A trilha é uma lista de pontos em coordenadas do mundo, ligados em ordem por trechos retos: uma **rota**. É a mesma estrutura do contorno do losango, só que aberta. O comprimento dela é a soma dos comprimentos dos trechos, cada um medido com `subtract` e `lengthOf`. De `(0, 0, 0)` a `(30, 0, 0)` e dali a `(30, 40, 0)`, a rota mede 30 + 40 = 70.

O ponto importante é onde a medida é feita. No mundo, o trecho de 40 mede sempre 40. Na tela ele pode medir 40, 33 ou quase nada, conforme a câmera: visto de ponta, um trecho comprido encolhe até virar um ponto. Um sinal que andasse em velocidade constante **na tela** chegaria mais cedo ou mais tarde dependendo de onde você olha. A placa não funciona assim, e o motor também não deve.

```figure route-orbit
Dois sinais na mesma rota: o que mede no mundo faz a curva aos 3 segundos em qualquer vista, e o que mede na tela muda de hora quando a câmera gira.
```

Com 10 unidades por segundo, os 30 do primeiro trecho levam 3 segundos. Vista de frente e quase do chão, a 10° de elevação, a rota mede 30 e 6,9 na tela, e um sinal que gastasse os mesmos 7 segundos por igual na imagem só faria a curva aos 5,68 s. Vista de lado, faria aos 0,81 s. Na isométrica os dois coincidem, porque ela encolhe X e Y na mesma proporção, e é por isso que o erro passa despercebido até a câmera girar.

## Da distância ao ponto

Dada uma distância andada desde o começo, onde o sinal está? Gaste a distância trecho a trecho. Enquanto ela for maior que o trecho, desconte o trecho inteiro e passe ao seguinte. Quando couber, o que sobrou dividido pelo comprimento do trecho é a fração do caminho dentro dele, e a `lerpPoint` da etapa 3 faz o resto.

```figure route-distance
A rota vista de cima: a distância andada é gasta trecho a trecho, e o que sobra diz até onde o sinal entrou no último.
```

Três bordas pedem decisão. Uma distância negativa fica no começo. Uma distância maior que o total fica no fim. E um trecho de comprimento zero, dois pontos iguais em seguida, é pulado: dividir o que sobrou por zero daria `NaN`, e esse valor não pode chegar ao desenho.

## Velocidade constante

Seria mais curto dar a cada trecho a mesma duração e interpolar dentro dele. O sinal então correria nos trechos compridos e se arrastaria nos curtos, mudando de velocidade a cada esquina. Passar pela distância conserta isso: a velocidade vezes os segundos dá a distância, e a distância não sabe onde ficam as esquinas.

Na rota do exemplo, a 10 unidades por segundo, o sinal está em `(15, 0, 0)` aos 1,5 s, em `(25, 0, 0)` aos 2,5 s e em `(30, 5, 0)` aos 3,5 s. Um segundo a mais, dez unidades a mais, em linha reta ou dobrando a esquina.

## Ida, volta e a chegada

O sinal vai até o fim da rota, volta ao começo e repete. Uma ida e volta mede o dobro do comprimento, e o resto da divisão por esse dobro joga qualquer instante dentro de um único ciclo:

```ts
const travelled = (seconds * speed) % (2 * total);
const returning = travelled >= total;
```

Na primeira metade do ciclo a posição fica a `travelled` do começo. Na segunda, o sinal está voltando, e a posição fica a `2 * total - travelled` do começo. O campo `lit` guarda qual ponta ele tocou por último: vira 1 no instante exato da chegada ao fim e volta a 0 quando ele retorna à partida. O projetor usa esse número para mudar a cor do chip.

Na placa, a rota mede 137 e a velocidade é 32. A RAM acende aos 137 / 32 = 4,28125 s, e a CPU volta a acender aos 8,5625 s. Faça a conta antes de tocar a animação e confira no relógio do painel.

## O relógio manda

Repare no que `signal` recebe: a rota, a velocidade e os segundos. Não há câmera na lista, nem quadro anterior, nem posição guardada. Daí saem todas as garantias desta etapa.

Girar a câmera durante a viagem muda onde o sinal aparece na tela, e não muda onde ele está na placa nem quando chega. Pausar é o relógio parar de andar. Avançar quadro a quadro é somar uma fração fixa de segundo. Voltar o tempo é pedir um número menor, e o sinal reaparece onde esteve, porque a mesma pergunta dá sempre a mesma resposta. Diminuir a velocidade da simulação mexe no relógio, e não na conta.

É a ideia da etapa 3, um ponto entre A e B calculado a partir de `t`, com o motor inteiro construído em volta dela. Daqui em diante o **Projetor de bolso** é seu: escolha um vértice e siga os números dele do espaço local até o painel, troque qualquer peça pela de referência para comparar, e exporte o quadro que estiver na tela como um SVG, com os pontos que as suas funções calcularam.

## Do seu motor a uma placa de vídeo

Dá para contar o trabalho de um quadro. Chegar ao espaço da câmera custa a cada canto três subtrações e três produtos escalares, que somam nove multiplicações. A perspectiva pede mais duas multiplicações e duas divisões. A placa do projetor tem 8 caixas, ou 64 cantos, sem contar trilhas e contatos: 704 multiplicações por quadro. Uma cena de jogo pode ter milhões de cantos, 60 vezes por segundo, e é por isso que essa conta ganhou um processador só para ela.

O seu motor escolhe faces, ordena peças e escreve contornos. Uma placa de vídeo recebe os mesmos cantos e faz a mesma conta com quatro números por ponto, como na leitura **Quatro números e uma divisão**. No lugar de ordenar, ela guarda uma profundidade por pixel, como em **Um número por pixel**, e pinta os pixels ela mesma. O caminho entre a peça e a tela é o que você já escreveu.
