
## A campainha

A placa pôs um quadro na memória, e o processador está rodando outra coisa. Para avisar, a placa levanta uma **interrupção**: o processador larga o que fazia, guarda o estado, roda uma função do driver, e volta.

Com um quadro de vez em quando, isso é ideal. O quadro é atendido em microssegundos, e enquanto nada chega nada se gasta.

Agora encha o cabo. Um enlace de um gigabit leva até 1.488.095 dos menores quadros por segundo, um a cada 672 nanossegundos. Se cada interrupção custasse um microssegundo, o processador já estaria atrasado. E piora: as interrupções passam na frente de tudo, então o computador gasta o tempo todo recebendo quadros e nenhum tratando deles. Os programas que deviam lê-los não rodam, as filas enchem, e tudo o que foi recebido vai para o lixo. Esse estado tem nome, **receive livelock**, e visto de fora parece um computador travado.

## Em turnos

A saída é usar a campainha só para acordar. Quando o primeiro quadro chega, o driver **desliga** a interrupção e pede um turno ao sistema. Nesse turno ele recolhe quadros do anel um atrás do outro, sem campainha nenhuma. Quando o anel esvazia, ele liga a interrupção de novo e volta a dormir.

Cada turno tem um limite, o **orçamento**. Se o driver o gasta inteiro, pode haver mais quadros, mas também há outros esperando o processador. Então ele pede outro turno e vai para o fim da fila, com a interrupção ainda desligada.

O resultado se ajusta sozinho. Numa rede calma há uma interrupção por quadro, e a resposta é imediata. Sob carga, quase nenhuma. No Linux isso se chama NAPI, e o orçamento usual é de 64 quadros.

No caminho completo, escolha **Uma rajada**. web manda 12 pings seguidos, e a placa interrompe 3 vezes para entregá-los, em vez de 12.

## O quadro que ninguém viu

Há um momento ruim, no fim do turno. O driver olha o anel, vê que está vazio, e liga a interrupção. Se um quadro chega **entre** a olhada e a ligada, a campainha não toca, porque estava desligada. E o driver não olha de novo, porque já olhou.

```figure interrupt-race
O fim de um turno, nas duas ordens. Escolha quando o quadro chega e veja se alguém o nota.
```

O quadro está a salvo no anel e será entregue quando o próximo chegar. Numa rede com movimento ninguém percebe. Às três da manhã, aquele quadro é a resposta ao pedido de alguém, e ele espera por segundos.

O conserto é trocar a ordem: ligue, e **então** olhe mais uma vez. Se havia algo, desligue de novo e peça um turno. Um quadro que chega antes da olhada é visto por ela. Um que chega depois encontra a campainha ligada. Não há terceiro caso.

O mesmo raciocínio está em todo programa que dorme até ser chamado: uma thread que espera uma fila, um processo que espera um arquivo. Primeiro diga que quer ser chamado, depois confira, depois durma.

