# Do estado à tela
summary: A janela que rola só o necessário, a coluna do texto que não é a da tela, e por que um editor escreve só as linhas que mudaram.

## Uma janela sobre o texto

O texto tem mil linhas e a tela mostra quarenta. O que aparece é uma **janela** sobre o texto, e quatro números a descrevem: `top`, a primeira linha visível; `left`, a primeira coluna visível; e `height` e `width`, quantas linhas e colunas cabem. Os dois últimos vêm do tamanho da janela do programa. Os dois primeiros são estado do editor, como o cursor.

Depois de cada tecla, o editor precisa garantir uma coisa: o cursor está dentro da janela. A regra mais simples que faz isso é rolar **só o necessário**. Se a linha do cursor está acima da janela, ela vira a primeira: `top = cursor`. Se está abaixo, vira a última: `top = cursor - height + 1`. Se já está dentro, nada muda.

```figure viewport
A janela de 4 linhas sobre um texto de 12. Ela só anda quando o cursor sai dela.
```

O `+ 1` é onde quase todo mundo erra. Com 4 linhas e `top` em 1, a janela mostra as linhas 1, 2, 3 e 4: a última é `top + height - 1`. Para ela ser a linha do cursor, `top` precisa ser `cursor - height + 1`.

A regra também tem memória. Com o cursor na linha 4, a janela pode começar em 1, 2, 3 ou 4, conforme o caminho que ele fez até ali. Descer até a 5 e voltar para a 4 deixa `top` em 2, porque a 4 já estava à vista. Por isso o `top` precisa ser guardado, e não dá para calculá-lo só pelo cursor. De lado, com `left` e `width`, a conta é a mesma.

## Coluna do texto e coluna da tela

O cursor guarda uma coluna do texto: quantos caracteres há antes dele na linha. A tela conta outra coisa, colunas de mesma largura, e as duas contas se separam quando aparece uma tabulação.

Uma **tabulação** é um caractere só, e não tem largura fixa: ela vai até a próxima **parada**, a próxima coluna que é múltiplo de 4 neste curso, de 8 no Vim e no Kilo. Em `a⇥b⇥c`, o `a` fica na coluna 0 da tela, a primeira tabulação ocupa as colunas 1, 2 e 3, o `b` cai na 4, a segunda tabulação ocupa a 5, a 6 e a 7, e o `c` cai na 8. No texto, eles estão nas colunas 0, 1, 2, 3 e 4.

```figure tab-stops
A mesma linha no texto e na tela. Ponha letras antes da tabulação e veja a largura dela mudar.
```

A conta de cada tabulação é `4 - x % 4`, em que `x` é a coluna da tela onde ela começa. Com uma letra antes, ela ocupa 3 colunas; com três, 1; com quatro, a palavra completa a parada e a tabulação salta 4 de novo. Mudar uma letra no começo da linha pode mover ou não o que vem depois da tabulação, e é isso que mantém as colunas de uma tabela alinhadas.

Para achar a coluna da tela é preciso percorrer a linha desde o começo, somando larguras. A janela rola por colunas da tela, e não do texto: com duas tabulações no começo da linha, o cursor pode estar na coluna 3 do texto e na 9 da tela. O mesmo vale para outros caracteres largos: num terminal, um ideograma chinês ocupa duas colunas.

## O custo de pintar é o da tela

Uma janela de 40 linhas por 100 colunas mostra no máximo 4.000 caracteres, num arquivo de 1 KB e num de 1 GB. Se o editor corta as linhas visíveis antes de pintar, o trabalho depende do tamanho da tela, que não cresce com o arquivo. É por isso que a peça 8 devolve só as `height` linhas da janela, e não o texto inteiro para alguém cortar depois.

É a mesma pergunta do capítulo sobre as estruturas, com outra resposta: digitar deve custar o tamanho da edição, e pintar, o tamanho da tela. Um editor que refaz o desenho do arquivo inteiro a cada tecla fica lento num arquivo grande, mesmo com a melhor árvore por baixo.

## Só o que mudou

Quatro mil caracteres por tecla é pouco para um programa que desenha na memória do próprio computador. Para um terminal do outro lado de uma rede, é muito, e quase todos já estão na tela. Um `x` muda uma linha; um `l` não muda nenhuma.

O Vim guarda uma cópia do que está na tela, um array chamado `ScreenLines`, e trabalha em duas camadas. Primeiro ele marca que linhas do texto a tecla mudou, e só monta essas. Depois compara cada linha montada com a cópia, e manda ao terminal só os caracteres que diferem. O comentário no alto do `screen.c` diz isso em uma frase: a saída é minimizada lembrando o que já está na tela.

```figure repaint-diff
A tela que já está lá e a que deveria estar. Só as linhas acesas precisam ser escritas.
```

Rolar é o caso ruim. Um `j` na última linha da janela muda todas as linhas de lugar, então as cinco diferem, e o texto que falta é de uma só. Os terminais têm um comando para isso: o programa marca uma faixa de linhas e manda empurrá-la uma para cima, sem reenviar o que ela contém. Com ele, rolar uma linha volta a custar uma linha, e apagar uma com `dd` também.

Guardar uma cópia traz uma obrigação: ela precisa ser igual à tela de verdade. Se outro programa escreve no mesmo terminal, a cópia continua dizendo que está tudo certo, e o estrago fica na tela. É para isso que existe o `<C-l>` do Vim, que joga a cópia fora e pinta tudo de novo.

O Kilo escolhe o contrário e repinta todas as linhas a cada tecla. Para a tela não piscar, ele junta tudo numa escrita só e esconde o cursor enquanto ela acontece. A página deste curso faz parecido: refaz as linhas da janela e deixa o WebKit decidir que pixels mudaram. As duas funcionam porque a tela é pequena e está perto. A ideia de comparar o que se quer com o que já está lá voltou nas interfaces de hoje, e é o que o React faz com os elementos de uma página.

## Experimente

No Editor de bolso, desça com `j` até o texto rolar, e depois suba com `k`: o cursor atravessa a janela inteira antes de ela se mexer. Experimente `G` e `gg` e veja onde a linha do cursor para. Depois entre no modo Inserção, digite uma tabulação no começo de uma linha e compare a coluna que o painel mostra com a posição do cursor na tela.
