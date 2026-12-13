## Bytes sem bordas

Quando ana escreve um pedido de 72 bytes, web não recebe "um pedido". Recebe bytes, na ordem certa, em quantos pedaços a rede quiser. Pode ser um pedaço só; podem ser dois, cortados no meio de `Host`; pode ser um pedaço com o fim deste pedido e o começo do próximo. O `send` de um lado e o `recv` do outro não têm relação nenhuma de tamanho.

Isso é o que quer dizer o TCP ser um **fluxo de bytes**. Ele garante que os bytes chegam todos, uma vez cada, na ordem; não garante nada sobre como eles são agrupados. Quem precisa de mensagens é que tem que marcar onde elas acabam, e o HTTP marca com o CRLF no fim de cada linha, a linha vazia no fim dos cabeçalhos e o `Content-Length` no fim do corpo.

## O UDP é o contrário

O curso compara o TCP com o UDP, e a comparação ajuda a ver o que o TCP faz. O UDP manda **datagramas**: cada `send` vira um pacote, e do outro lado cada `recv` devolve um pacote inteiro, com a mesma borda. Mas um datagrama pode se perder, chegar duas vezes ou passar à frente do anterior, e ninguém avisa.

```
                       TCP                          UDP
unidade                fluxo de bytes               datagrama
bordas das mensagens   não preserva                 preserva
perda                  retransmite                  não percebe
ordem                  garante                      não garante
conexão                handshake antes, FIN depois  nenhuma
```

O HTTP até a versão 2 usa o TCP porque precisa de tudo chegando; as bordas ele mesmo faz. O HTTP/3 trocou o TCP pelo QUIC, que roda em cima do UDP e refaz a confiabilidade por conta própria, por motivos do último capítulo.

## Ler aos pedaços

O primeiro exercício do curso lê um arquivo de texto 8 bytes por vez e monta as linhas: guarda o que veio, procura um `\n`, entrega a linha quando acha e continua com a sobra. Depois troca o arquivo por uma conexão TCP, e o código não muda. É o mesmo problema.

Todas as peças desta parte seguem esse molde. Elas recebem o que chegou até agora e respondem quanto conseguiram usar:

```
parseRequestLine("GET / HT")             → nada ainda, 0 bytes usados
parseRequestLine("GET / HTTP/1.1\r\nHo") → GET / 1.1, 16 bytes usados
```

Quem chama guarda os bytes que não foram usados e tenta de novo quando chegar mais. Nenhuma peça bloqueia esperando o resto, e nenhuma descarta o que ainda não entendeu. É a ideia do `Reassembler` um andar acima: lá a espera era por um buraco no meio; aqui é por um CRLF no fim.

## Para ver

Na Rede de bolso, escolha o cenário **GET /livro com perda**. A resposta tem uns 6 mil bytes e sai de web em sete segmentos; o terceiro se perde no enlace e só chega depois da retransmissão. Para o parser de ana, nada disso aparece: ele recebe bytes em ordem, em pedaços que não têm nada a ver com as linhas do HTTP.

Com o `nc` dá para ver a mesma coisa na sua máquina. Num terminal, `nc -l 42069` fica ouvindo e imprime o que chegar; noutro, `curl http://localhost:42069/` manda um pedido. O `nc` mostra o pedido cru, com uma linha vazia no fim, e o `curl` fica esperando uma resposta que ninguém vai mandar.
