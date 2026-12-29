## Uma carta em três envelopes

A rede deste curso tem três máquinas que importam agora. **ana** é o cliente, **web** é o servidor, e **r1** é o roteador entre as duas. ana e r1 estão na mesma rede local, a `lan`; r1 e web se ligam por outro enlace, a `wan`. Por isso r1 tem uma placa de rede em cada lado: `eth0` na lan e `eth1` na wan. Ele é o **gateway** de ana, a máquina a quem ela entrega o que vai para fora da lan.

Três siglas aparecem antes de serem explicadas a fundo. O endereço **IP** diz onde uma máquina está na internet, e vale de ponta a ponta. O **MAC** é o endereço de uma placa de rede, e só serve dentro de um enlace. O **TTL** é um contador que cada roteador diminui, para que um datagrama perdido não circule para sempre.

No cenário Handshake, o programa em ana escreve 24 bytes para web. Esses bytes não viajam sozinhos. Cada camada da pilha põe um envelope em volta do que recebeu da camada de cima, escreve nele o que ela precisa saber, e passa para a camada de baixo. Do outro lado, cada camada abre o seu envelope e entrega o conteúdo para cima.

```figure layer-envelopes
Os 24 bytes da aplicação dentro de um segmento TCP, dentro de um datagrama IP, dentro de um quadro Ethernet. Troque o enlace para ver o que muda quando r1 passa o datagrama adiante.
```

Cada envelope tem nome próprio. O TCP monta **segmentos**, o IP monta **datagramas**, o Ethernet monta **quadros**. Quando alguém diz que um pacote se perdeu, vale perguntar em qual camada: na rede de bolso, o que se perde no fio é sempre um quadro, e com ele vai tudo o que estava dentro.

## Quem abre cada envelope

Os três envelopes têm alcances diferentes, e é isso que faz a separação valer a pena.

- O quadro Ethernet só existe dentro de um enlace. O quadro de ana vai até r1 e acaba ali. Para seguir pela wan, r1 monta um quadro novo, com o MAC da eth1 como origem e o de web como destino.
- O datagrama IP vai de ponta a ponta, de 10.0.0.2 até 192.168.7.10. r1 lê o endereço de destino, tira 1 do TTL e põe o datagrama no quadro novo. No cabeçalho IPv4 de verdade há também um checksum, que cobre o TTL e por isso é refeito a cada salto; o resto não muda.
- O segmento TCP só é aberto nas pontas. r1 não olha porta, número de sequência nem janela: para ele, o segmento é carga.

Essa divisão explica por que o roteador é simples e o TCP é complicado. Quem está no meio só precisa saber para onde mandar. Garantir que os bytes chegam inteiros e em ordem fica para as duas pontas, que são as únicas que sabem o que está sendo transmitido.

Por que não garantir a entrega em cada enlace, e poupar as pontas? Porque não bastaria. r1 pode receber o quadro inteiro e depois descartar o datagrama porque a fila encheu, ou estragar um byte na própria memória. Nenhum enlace viu erro, e web não recebeu o que ana mandou. Só quem está nas pontas consegue conferir, e se elas precisam conferir de qualquer jeito, a garantia do meio é trabalho repetido. Um enlace ainda pode ajudar: o Wi-Fi retransmite o quadro que se perde no ar, porque esperar a ponta perceber sairia mais caro. Isso é desempenho, e não garantia. O argumento se chama **fim a fim**, e vem de um artigo de Saltzer, Reed e Clark, de 1984.

Na rede de bolso os cabeçalhos são objetos. Numa placa de verdade eles são bytes em posições fixas, e o primeiro SYN da ana ficaria assim. Cada linha do IP e do TCP tem 32 bits, como nos desenhos das RFCs:

```figure tcp-header-bytes
O primeiro SYN da ana, byte a byte. Toque num campo para ver o que ele diz e quem o lê; depois de r1, só os MACs, o TTL e o checksum do IP mudam.
```

Troque o enlace e compare. Os dois MACs mudam, porque o quadro é outro. No IP mudam o TTL, de `40` para `3F` (64 e 63 em hexadecimal), e o checksum, que cobre o TTL. Os 20 bytes do TCP são idênticos: r1 não teve motivo para olhar nenhum deles. O enchimento do fim existe porque o Ethernet não aceita quadro com menos de 46 bytes de carga, e um SYN sem dados tem só 40.

## As peças da pilha, de cima para baixo

A pilha que você vai escrever tem seis peças. Cada uma mora numa camada e só conversa com as vizinhas.

- `ByteStream`: a fila entre a aplicação e o TCP. Cada ponta da conexão tem duas, uma de saída e uma de entrada: o que ana escreve na saída dela reaparece, byte a byte, na entrada de web.
- `Reassembler`: dentro do TCP, do lado que recebe. Junta pedaços que chegam fora de ordem e escreve no `ByteStream` na ordem certa.
- `TCPReceiver`: transforma segmentos que chegam em pedaços para o `Reassembler` e responde com o ack e a janela.
- `TCPSender`: lê o `ByteStream` de saída, corta em segmentos, guarda o que está no ar e retransmite o que se perde.
- `NetworkInterface`: a fronteira entre IP e Ethernet. Põe datagramas em quadros e usa o ARP para descobrir o MAC do próximo salto.
- `Router`: camada IP, só em r1. Decide por qual interface sai cada datagrama.

O desenho abaixo mostra onde cada peça roda, e o caminho dos 24 bytes por elas. Cada ponta tem emissor e receptor, porque a conexão leva bytes nos dois sentidos.

```figure layers-by-machine
Os 24 bytes descem as camadas da ana, sobem só até o IP em r1 e sobem todas em web.
```

O que liga as peças é do curso e não muda: a conexão que junta emissor e receptor (o `TCPPeer` do CS 144), os hosts, os enlaces e o relógio. Os hosts não têm roteador: eles só decidem se o destino está na própria rede ou se vai para o gateway, e isso também é cola do curso.

## Por que tanta camada

Cada camada ignora o que acontece nas outras. O `TCPSender` recebe uma função `transmit` e nunca sabe se a mensagem vai por Ethernet, por rádio ou por um pombo. A `NetworkInterface` não sabe que há um segmento TCP dentro do datagrama. É essa ignorância que permite ao curso trocar uma peça de referência pela sua e deixar todo o resto funcionando: se a rede quebra, dá para ver em qual camada.

O preço é que cada envelope ocupa espaço. Numa rede Ethernet de verdade, um quadro carrega no máximo 1.500 bytes de datagrama, e esse limite é a **MTU** (*maximum transmission unit*). Tirando 20 bytes do cabeçalho IP e 20 do TCP, sobram 1.460 para dados, que são o **MSS** (*maximum segment size*). Na rede de bolso, o limite de dados por segmento é redondo: `MAX_PAYLOAD_SIZE`, 1.000 bytes. É por isso que os 3.000 bytes do cenário Perda no meio saem em três segmentos.

O custo é quase o mesmo para um segmento cheio e para um vazio. Além dos cabeçalhos, a placa manda 8 bytes de preâmbulo antes do quadro, 4 de CRC no fim, e deixa um intervalo de 12 até o próximo. São 78 bytes de fio por segmento, fora os dados.

```figure mss-overhead
Quanto do fio é dado: arraste o tamanho do segmento. O cabeçalho custa o mesmo para 1 byte e para 1.460.
```

Um segmento cheio aproveita 94,9% do fio. Um de 1 byte aproveita 1,2%, porque ainda leva 5 bytes de zeros para o quadro chegar ao mínimo. Por isso um TCP de verdade junta escritas pequenas antes de mandar, como mostra o capítulo “O que um TCP real tem a mais”.

## Para ver

Abra a Rede de bolso no cenário Handshake e acompanhe o primeiro SYN. Ele sai de ana dentro de um quadro para o MAC de r1, chega a r1, e sai de novo pela eth1 dentro de outro quadro, para o MAC de web. O datagrama é o mesmo nas duas pontas, com o TTL caindo de 64 para 63. O segmento lá dentro não mudou um bit.
