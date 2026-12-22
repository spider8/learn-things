## O arame engana

Desenhe as doze arestas de uma caixa e olhe por alguns segundos. O canto do meio ora parece o mais próximo, ora o mais distante, e a caixa vira do avesso sem que nada no desenho mude. A projeção jogou fora a profundidade, e com todas as arestas à mostra as duas leituras são igualmente válidas.

Uma caixa de verdade não deixa ver o fundo. Das seis faces, no máximo três estão viradas para quem olha. O trabalho desta etapa é descobrir quais, com uma conta que não dependa de olhar o desenho.

## A normal de uma face

Imagine um prego espetado numa face, perpendicular a ela, apontando para fora da caixa. Esse prego é a **normal**. A do tampo aponta para cima, a da base para baixo, a de cada parede para o lado dela.

Para calcular a normal, bastam dois passos sobre a face: do primeiro canto ao segundo, e do primeiro ao terceiro. Existe uma conta que recebe duas setas e devolve uma terceira, perpendicular às duas, o **produto vetorial**:

```ts
function cross(a: Vec3, b: Vec3): Vec3 {
  return [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]];
}
```

Cada componente do resultado ignora a própria posição e cruza as outras duas. No tampo de `box(2, 3, 5)` os passos são `(2, 0, 0)` e `(2, 3, 0)`, e o resultado é `(0, 0, 6)`: sem nada em X e em Y, e 6 para cima. O tamanho, 6, é a área do retângulo de 2 por 3, e por enquanto não interessa. Interessa a direção.

## De frente ou de costas

Agora compare a normal com a direção em que o olho está. Na isométrica o olho fica na direção `(1, 1, 1)`: para o lado dos X positivos, dos Y positivos e para o alto. A conta que compara duas setas é o **produto escalar**: multiplique componente a componente e some.

```ts
dot([0, 0, 6], [1, 1, 1]);  // 6: o tampo está de frente
dot([0, 0, -6], [1, 1, 1]); // -6: a base está de costas
dot([1, -1, 0], [1, 1, 1]); // 0: de perfil
```

O sinal é a resposta. Positivo quer dizer que as duas setas apontam para o mesmo lado, e a face encara o olho. Negativo quer dizer lados opostos. Zero quer dizer ângulo reto: a face está de perfil e viraria um risco. A peça `isFacing` só devolve `true` no caso positivo, com uma folga minúscula, porque depois de senos e raízes um zero raramente chega como zero exato.

Esconder as faces que não passam nesse teste é o **descarte de faces de costas**. Numa caixa sozinha ele resolve tudo: das seis faces sobram o tampo e duas paredes, e as três nunca se cobrem.

## A ordem dos cantos

De onde a conta sabe o que é "fora"? Da ordem em que a face lista os cantos. Trocar os dois passos de lugar no produto vetorial inverte o resultado, então percorrer a face no sentido contrário dá a normal apontando para dentro. É por isso que a etapa 7 insistiu em listar todas as faces no mesmo sentido, vistas de fora.

O laboratório tem um controle que inverte a ordem de uma face. Ela some, porque passa a ser tratada como se estivesse de costas, e abre um buraco na caixa. Os pontos continuam certos. É o mesmo tipo de erro do losango cruzado, agora com consequência em 3D.

## Entre duas peças

Com mais de uma peça na cena, faces de frente de peças diferentes podem se cobrir. A saída mais simples é pintar como quem pinta um quadro: primeiro o que está longe, depois o que está perto, e a tinta de cima cobre a de baixo. Isso é o **algoritmo do pintor**. A peça `paintOrder` recebe a profundidade de cada peça, medida no centro dela ao longo da direção do olhar, e devolve os índices do maior para o menor. No empate ela mantém a ordem da lista, para o desenho não piscar entre dois quadros.

## Onde ordenar pelo centro falha

Um número por peça é pouco para peças de tamanhos muito diferentes. A cena de duas peças do laboratório mostra isso: uma barra comprida e um cubo pequeno parado na frente de uma das pontas dela. O centro da barra fica no meio dela, mais perto do olho que o centro do cubo. O pintor conclui que o cubo está atrás, pinta o cubo primeiro e a barra por cima.

Dá para conferir com o produto escalar. O centro da barra é `(0, −7, 17)`, e o produto dele com `(1, 1, 1)` é 10. O do cubo é `(−77, 37, 15)`, e o produto é −25. Quanto maior o produto, mais perto do olho. O painel mostra o mesmo número com o sinal trocado, para que crescer queira dizer afastar: profundidade −10 para a barra e 25 para o cubo.

O conserto é dividir a barra. Cada pedaço tem o próprio centro, o pedaço que passa atrás do cubo fica com profundidade 65, maior que os 25 dele, e a ordem sai certa. Por isso este curso combina os limites da cena: caixas separadas umas das outras, torres em que cada peça declara o andar em que está, e câmera sempre acima do chão. Motores maiores guardam a profundidade de cada pixel para não depender de ordem nenhuma, e isso fica fora do que construímos aqui.

O par de produtos desta etapa volta logo. O escalar mede a luz na etapa 9 e as coordenadas da câmera na etapa 10, e decide no globo qual metade da esfera está virada para você.
