## Bytes sem bordas

Quando ana escreve um pedido de 72 bytes, web não recebe "um pedido". Recebe bytes, na ordem certa, em quantos pedaços a rede quiser. Pode ser um pedaço só; podem ser dois, cortados no meio de `Host`; pode ser um pedaço com o fim deste pedido e o começo do próximo. O `send` de um lado e o `recv` do outro não têm relação nenhuma de tamanho.

Isso é o que quer dizer o TCP ser um **fluxo de bytes**. Ele garante que os bytes chegam todos, uma vez cada, na ordem; não garante nada sobre como eles são agrupados. Quem precisa de mensagens é que tem que marcar onde elas acabam, e o HTTP marca com o CRLF no fim de cada linha, a linha vazia no fim dos cabeçalhos e o `Content-Length` no fim do corpo.

O engano é fácil de cometer porque, na sua máquina, com mensagens pequenas, cada `recv` costuma devolver um `send` inteiro. É coincidência de tempo, e não garantia. O código que conta com ela passa em todos os testes locais e quebra na primeira rede com atraso.

## O UDP é o contrário

Comparar o TCP com o UDP, o outro transporte, ajuda a ver o que o TCP faz. O UDP manda **datagramas**: cada `send` vira um pacote, e do outro lado cada `recv` devolve um pacote inteiro, com a mesma borda. Mas um datagrama pode se perder, chegar duas vezes ou passar à frente do anterior, e ninguém avisa. E, se o `recv` pedir menos bytes do que o datagrama tem, o resto é jogado fora: um `recv(4)` sobre um datagrama de 6 bytes devolve 4, e o seguinte já traz outro datagrama.

```figure tcp-udp-boundaries
Os mesmos três envios. Mude o `recv` e perca um pacote: o TCP perde as bordas, o UDP perde mensagens.
```

Lado a lado:

| | TCP | UDP |
|---|---|---|
| **Unidade** | fluxo de bytes | datagrama |
| **Bordas das mensagens** | não preserva | preserva |
| **Perda** | retransmite | não percebe |
| **Ordem** | garante | não garante |
| **Conexão** | handshake antes, FIN depois | nenhuma |

O HTTP até a versão 2 usa o TCP porque precisa de tudo chegando; as bordas ele mesmo faz. O HTTP/3 trocou o TCP pelo QUIC, que roda em cima do UDP e refaz a confiabilidade por conta própria, pelos motivos do capítulo *Bytes, HTTP/2 e HTTP/3*.

## Ler aos pedaços

Um jeito de sentir isso é ler um arquivo de texto poucos bytes por vez e montar as linhas: guardar o que veio, procurar um `\n`, entregar a linha quando achar e continuar com a sobra. Troque o arquivo por uma conexão TCP e o código não muda: é o mesmo problema.

Todas as peças desta parte seguem esse molde. Quem chama junta o que chegou num **buffer** e o entrega à peça; a peça responde quantos bytes conseguiu usar. Usou 16? Eles saem do buffer, e o que sobra é o começo da próxima linha. Usou 0? Não é um erro: falta byte, e o jeito é esperar e chamar de novo com mais.

```figure request-line-bytes
Corte os 72 bytes onde quiser e reproduza: a peça só consome quando a linha fecha, e o pedido entendido é sempre o mesmo.
```

Nenhuma peça bloqueia esperando o resto, e nenhuma descarta o que ainda não entendeu. É a ideia do `Reassembler` um andar acima: lá a espera era por um buraco no meio; aqui é por um CRLF no fim.

## O que a espera custa

O molde tem dois preços. O primeiro é procurar de novo. Cada chamada varre o buffer desde o começo atrás do CRLF, e com um byte por vez os 72 bytes do pedido são olhados 671 vezes: 1 + 2 + … + 16 na primeira linha, e o mesmo nas outras. Aqui não faz diferença. Numa linha de 8 KB entregue assim seriam 33 milhões, e por isso um parser de produção lembra até onde já procurou.

O segundo é a memória. Um cliente que nunca manda o CRLF faz o buffer crescer sem fim, e mil clientes assim derrubam o servidor. Todo servidor de verdade põe um limite: o Node recusa cabeçalhos acima de 16 KB, e o nginx, linhas acima de 8 KB. O nosso não põe nenhum, e isso já bastaria para não o deixar na internet.

## Para ver

Na Rede de bolso, escolha o cenário **GET /livro com perda**. A resposta tem uns 6 mil bytes e sai de web em sete segmentos; o terceiro se perde no enlace e só chega depois da retransmissão. Para o parser de ana, nada disso aparece: ele recebe bytes em ordem, em pedaços que não têm nada a ver com as linhas do HTTP.

Com o `nc` dá para ver a mesma coisa na sua máquina. Num terminal, `nc -l 8080` fica ouvindo e imprime o que chegar; noutro, `curl http://localhost:8080/` manda um pedido. O `nc` mostra o pedido cru, com uma linha vazia no fim, e o `curl` fica esperando uma resposta que ninguém vai mandar.
