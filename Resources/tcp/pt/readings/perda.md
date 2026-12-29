## Duas perguntas

O emissor TCP vive respondendo duas perguntas. Quanto posso mandar sem ter resposta? E quanto tempo espero antes de concluir que algo se perdeu? A primeira resposta é a **janela**; a segunda, o **RTO**, o tempo de espera até retransmitir. Os dois números mudam durante a conexão, e os cenários Perda no meio e Janela cheia mostram cada um deles em ação.

## A janela do receptor

Sem janela, o jeito seguro seria mandar um segmento, esperar o ack e só então mandar o próximo. Com 1.000 bytes por segmento e 42 ms de ida e volta, isso dá 1.000 bytes a cada 42 ms: 23,8 kB/s. Trocar o fio por um mil vezes mais rápido não muda quase nada, porque o tempo todo é de espera.

A saída é deixar vários segmentos no caminho ao mesmo tempo. O que já saiu e ainda não foi confirmado está **em voo**, e o máximo que pode estar em voo é a janela. Em cada ida e volta sai no máximo uma janela, e daí vem a conta que limita qualquer conexão: **vazão ≤ janela ÷ RTT**, em que RTT é o tempo de ida e volta. Com os mesmos 42 ms, uma janela de 2.000 bytes dá 47,6 kB/s; os 32.000 da rede de bolso dão 762 kB/s, uns 6,1 Mbit/s; e 65.535 dão 1,56 MB/s, uns 12,5 Mbit/s.

Ao contrário, a mesma conta diz quanto precisa estar em voo para encher um enlace. Para 1 Gbit/s, que são 125 MB/s, com 42 ms, são 5,25 MB. Esse número é o **produto banda × atraso**. O campo da janela tem 16 bits e não passa de 65.535; o capítulo “O que um TCP real tem a mais” mostra a opção que o multiplica.

Quem escolhe o tamanho é o receptor. Todo segmento que volta traz, além do ack, quantos bytes ainda cabem do lado de lá: o espaço livre do `ByteStream` de entrada, limitado a 65.535. O emissor guarda dois números. UNA é o primeiro byte ainda não confirmado, e NXT é o próximo que vai sair. A regra é `UNA ≤ NXT ≤ UNA + janela`, sempre. Quando um ack confirma o começo, UNA avança e o limite avança junto: é a **janela deslizante**.

```figure sliding-window
A janela sobre o fluxo. Mude o tamanho dela, reproduza e perca um bloco: a moldura só anda quando o começo é confirmado.
```

Com a janela em 1.000, o emissor volta ao pare e espere do começo. Dobrar a janela dobra a vazão, até ela encher o enlace; depois disso, mais janela não ajuda. E um bloco perdido no começo para tudo. Os seguintes chegam, mas os acks repetem o número do buraco, UNA não anda, a janela enche e ana fica calada com três blocos já guardados do lado de lá.

## Em voo e o temporizador

Cada segmento enviado fica guardado numa lista até um ack cobri-lo por inteiro. Há um temporizador só, e não um por segmento. Ele começa quando sai um segmento e ele estava parado. Se o tempo chega ao RTO, o emissor manda de novo **só o segmento mais antigo da lista**, dobra o RTO e recomeça a contar. Quando chega um ack que cobre um segmento inteiro, o segmento sai da lista, o RTO volta ao inicial, a contagem de retransmissões zera e o temporizador recomeça, ou para se a lista ficou vazia. Um ack que cobre só parte de um segmento não tira nada da lista e não mexe no temporizador.

Essas regras são do CS 144, e a RFC 6298 é mais cuidadosa em dois pontos. Lá, todo ack que reconhece dados novos reinicia o temporizador, mesmo que cubra só parte de um segmento. E um RTO dobrado não volta ao inicial com qualquer ack: continua dobrado até haver uma medida nova do tempo de ida e volta, e o ack de um segmento retransmitido não serve de medida. Se foi o SYN que precisou ser repetido, os dados começam com um RTO de 3 s.

No cenário Perda no meio, ana manda três segmentos de 1.000 bytes e o do meio se perde na wan. O ack 1001 chega duas vezes, e a retransmissão só sai em 1.126 ms, 1.000 ms depois do ack novo. O ack repetido não reconhece nada novo e não mexe no temporizador.

Mesmo assim ele traz uma notícia: alguma coisa chegou depois do buraco. Um TCP de verdade aproveita essa pista. No terceiro ack repetido ele retransmite na hora, sem esperar o RTO; é a **retransmissão rápida**. São três, e não um, porque segmentos que só trocaram de ordem no caminho também produzem um ou dois repetidos. Com a opção **SACK**, cada ack ainda lista os blocos que chegaram depois do buraco, e o emissor descobre vários buracos de uma vez. Em Perda no meio nada disso ajudaria: depois do segmento perdido só há mais um, e só chega um repetido. A figura manda sete, para a diferença aparecer.

```figure loss-recovery
Escolha o que se perde e como o emissor descobre. As barras estão em escala: esperar o RTO custa um segundo; três acks repetidos, menos de uma ida e volta.
```

Perder o segmento 1001 custa 1.084 ms com o temporizador e 92 ms com os acks repetidos, contra 54 ms sem perda. Com dois buracos, a retransmissão rápida conserta um por ida e volta e termina em 136 ms; o SACK conserta os dois juntos e termina em 96. Perder o **último** segmento custa um RTO em qualquer caso, porque nada chega depois dele para gerar repetidos. O Linux manda então uma sonda depois de duas idas e voltas sem resposta (RFC 8985), justamente para provocar um ack. E perder só um ack não custa nada: o ack seguinte cobre os mesmos bytes.

O segundo inteiro de espera parece muito para um caminho de 42 ms de ida e volta, e é. O RTO inicial da rede de bolso é fixo em 1.000 ms. Um TCP de verdade mede o tempo de ida e volta durante a conexão e ajusta o RTO a partir dessa medida; o capítulo “O que um TCP real tem a mais” mostra a conta.

## Recuo exponencial

Quando um segmento não tem resposta, pode ser só azar, ou pode ser uma rede sobrecarregada. Nesse segundo caso, retransmitir no mesmo ritmo só piora a fila. Por isso cada retransmissão seguida dobra o RTO.

No cenário Roteamento, ana tenta abrir uma conexão com 8.8.8.8 e ninguém responde:

```figure rto-backoff
ana manda o SYN em 50 ms e o repete em 1.050 e 3.050 ms, porque o RTO dobra de 1 s para 2 s e 4 s. O cenário acaba antes do seguinte; sem resposta, a conexão desistiria 511 s depois do primeiro.
```

Se as retransmissões seguidas passam de 8, a conexão desiste. Somando as esperas de 1, 2, 4 e assim por diante até 256 s, são 511 s, mais de oito minutos. A rede de bolso não chega a mostrar isso, porque o cenário acaba antes. Um único ack que cobre um segmento inteiro zera a contagem.

## Janela zero e sondagem

A janela também pode fechar de vez. No cenário Janela cheia, a fila de entrada de web guarda no máximo 2.000 bytes, e a aplicação lê 500 a cada 250 ms. ana quer mandar 6.000. Com dois segmentos ela enche a janela, e os acks voltam com janela 1.000 e depois 0. ana não sabe se web vai ler logo ou nunca.

O receptor desta pilha não avisa quando a aplicação lê; ele só fala quando recebe um segmento. Se ana esperasse um aviso, as duas pontas ficariam paradas para sempre, cada uma esperando a outra.

A saída é a **sondagem**. Para o emissor, uma janela zero vale 1: ana manda um único byte. Se ele cabe, entra no fluxo e o ack traz a janela nova. Se não cabe, web descarta o byte e responde de novo com janela 0. O byte fica na lista como qualquer segmento e é repetido a cada RTO, mas sem dobrar o RTO e sem contar retransmissão: janela fechada não é sinal de rede congestionada, é só um receptor ocupado. Essa regra é do CS 144. A RFC 9293 recomenda esperar um RTO antes da primeira sonda e aumentar o intervalo entre as seguintes exponencialmente.

```figure window-fills
A fila de web enche, a janela fecha e ana sonda. Ligue o aviso de janela e compare o silêncio; depois desligue os dois.
```

web leu 500 bytes em 355 ms e já tinha espaço, mas a sonda seguinte só saiu em 1.210 ms. Foram 958 ms sem nada no fio, o preço de um receptor que não avisa. Um TCP de verdade manda uma **atualização de janela** quando a leitura abre espaço, e a sonda só serve para o caso de o aviso se perder.

Ligue o aviso na figura e o maior silêncio quase não muda: 834 ms. O motivo está na sonda. web descartou o byte 2.501, porque a janela era zero, mas ana já o conta como enviado. O aviso chega em 376 ms, ana manda 499 bytes a partir do 2.502, e eles ficam no `Reassembler`, depois de um buraco de um byte. Só o RTO, em 1.168 ms, manda o 2.501 de novo. O Linux evita o buraco com uma sonda vazia, que leva o número de um byte já confirmado: web responde com a janela, e nenhum byte novo se perde.

## Avisar demais também custa

A primeira sonda da Janela cheia abriu uma janela de 499 bytes, e ana a usou na hora, com um segmento de 499. Imagine a aplicação de web lendo de 10 em 10 bytes, com um aviso a cada leitura. ana mandaria segmentos de 10 bytes, cada um com 40 bytes de cabeçalhos IP e TCP. Esse estado tem nome, **síndrome da janela boba**, e não se desfaz sozinho: cada segmento pequeno abre outro espaço pequeno.

A RFC 9293 manda evitar isso dos dois lados. O receptor só avança a janela anunciada quando ela cresce ao menos um segmento cheio ou metade da fila, o que for menor. O emissor espera ter um segmento cheio para mandar. A rede de bolso não faz nem um nem outro, e por isso a janela de 499 aparece.

Os acks também têm custo. Aqui cada segmento recebe o seu. Um receptor de verdade atrasa: confirma a cada dois segmentos cheios, ou em menos de 500 ms se o segundo não vier, e assim metade dos acks nem existe. A exceção é o que chega fora de ordem, que ele confirma na hora, porque são esses acks repetidos que avisam da perda.

## Para ver

Abra a Rede de bolso no cenário Perda no meio e veja o segundo de silêncio entre o ack repetido e a retransmissão. Depois, em Janela cheia, acompanhe as sondas de 1 byte e os acks com janela 0.
