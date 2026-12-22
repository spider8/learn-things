## Duas perguntas

O emissor TCP vive respondendo duas perguntas. Quanto posso mandar sem ter resposta? E quanto tempo espero antes de concluir que algo se perdeu? A primeira resposta é a **janela**; a segunda, o **RTO**, o tempo de espera até retransmitir. Os dois números mudam durante a conexão, e os cenários Perda no meio e Janela cheia mostram cada um deles em ação.

## A janela do receptor

Todo segmento que volta traz, além do ack, quantos bytes ainda cabem do lado de lá. Esse número é o espaço livre do `ByteStream` de entrada do receptor, limitado a 65.535 porque o campo tem 16 bits. O emissor pode ter no ar tantos números de sequência quantos a janela diz, contados a partir do último ack, e nem um a mais. A cada ack esse limite avança junto: é a **janela deslizante**. O que já saiu e ainda não foi reconhecido está **em voo**.

No cenário Janela cheia, a fila de entrada de web guarda no máximo 2.000 bytes, e a aplicação lê 500 a cada 250 ms. ana quer mandar 6.000.

```figure window-fills
Cada linha traz a hora em que a mensagem sai. web anuncia janela 2000, ana manda os bytes 1 a 2000 e os acks voltam com janela 1000 e depois 0; os outros 4.000 bytes esperam.
```

Com dois segmentos, ana preencheu a janela inteira e parou. Ela não sabe se web vai ler logo ou nunca; só sabe que não pode mandar mais do que web disse caber.

## Em voo e o temporizador

Cada segmento enviado fica guardado numa lista até um ack cobri-lo por inteiro. Há um temporizador só, e não um por segmento. Ele começa quando sai um segmento e ele estava parado. Se o tempo chega ao RTO, o emissor manda de novo **só o segmento mais antigo da lista**, dobra o RTO e recomeça a contar. Quando chega um ack que cobre um segmento inteiro, o segmento sai da lista, o RTO volta ao inicial, a contagem de retransmissões zera e o temporizador recomeça, ou para se a lista ficou vazia. Um ack que cobre só parte de um segmento não tira nada da lista e não mexe no temporizador. A RFC 6298 reinicia o temporizador a cada ack que reconhece dados novos, mesmo em parte de um segmento; este curso segue o CS 144.

No cenário Perda no meio, ana manda três segmentos de 1.000 bytes e o do meio se perde na wan.

```figure loss-recovery
Cada linha traz a hora em que ana manda ou recebe. O segmento 1001 se perde, o ack 1001 chega duas vezes, e a retransmissão só sai em 1.126 ms, 1.000 ms depois do ack novo.
```

O ack repetido não reconhece nada novo e não mexe no temporizador. Um TCP de verdade usa acks repetidos como pista de perda e retransmite depois do terceiro, sem esperar o RTO. O emissor desta pilha não faz isso; e aqui só chega um repetido, então nem a retransmissão rápida ajudaria.

O segundo inteiro de espera parece muito para um caminho de 42 ms de ida e volta, e é. O RTO inicial da rede de bolso é fixo em 1.000 ms. Um TCP de verdade mede o tempo de ida e volta durante a conexão e ajusta o RTO a partir dessa medida; o próximo capítulo mostra a conta.

## Recuo exponencial

Quando um segmento não tem resposta, pode ser só azar, ou pode ser uma rede sobrecarregada. Nesse segundo caso, retransmitir no mesmo ritmo só piora a fila. Por isso cada retransmissão seguida dobra o RTO.

No cenário Roteamento, ana tenta abrir uma conexão com 8.8.8.8 e ninguém responde:

```figure rto-backoff
ana manda o SYN em 50 ms e o repete em 1.050 e 3.050 ms, porque o RTO dobra de 1 s para 2 s e 4 s. O próximo seria em 7.050 ms, depois do fim do cenário.
```

Se as retransmissões seguidas passam de 8, a conexão desiste. Um único ack que cobre um segmento inteiro zera essa contagem.

## Janela zero e sondagem

Voltando à Janela cheia: ana recebeu janela 0. O receptor desta pilha não avisa quando a aplicação lê; ele só fala quando recebe um segmento. Se ana esperasse um aviso, as duas pontas ficariam paradas para sempre, cada uma esperando a outra.

A saída é a **sondagem**. Para o emissor, uma janela zero vale 1: ana manda um único byte. Se ele cabe, entra no fluxo e o ack traz a janela nova. Se não cabe, web descarta o byte e responde de novo com janela 0. O byte fica na lista como qualquer segmento e é repetido a cada RTO, mas sem dobrar o RTO e sem contar retransmissão: janela fechada não é sinal de rede congestionada, é só um receptor ocupado. Essa regra é do CS 144. A RFC 9293 recomenda esperar um RTO antes da primeira sonda e aumentar o intervalo entre as seguintes exponencialmente.

```figure window-probe
Cada linha traz a hora em que a mensagem sai ou a aplicação lê. A sonda do byte 2001 cabe e abre janela 499; a do byte 2501 não cabe em 210 ms, é repetida em 1.210 ms e volta com janela 1999.
```

web leu 500 bytes em 355 ms e já tinha espaço, mas a sonda seguinte só saiu em 1.210 ms. Esse quase um segundo parado é o preço de um receptor que não manda atualização de janela. Um TCP de verdade avisa quando a aplicação abre espaço, e a sonda só serve para o caso de esse aviso se perder.

## Para ver

Abra a Rede de bolso no cenário Perda no meio e veja o segundo de silêncio entre o ack repetido e a retransmissão. Depois, em Janela cheia, acompanhe as sondas de 1 byte e os acks com janela 0.
