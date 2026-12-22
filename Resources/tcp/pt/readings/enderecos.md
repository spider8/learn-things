## Três endereços, três perguntas

Um segmento que sai de ana para web carrega três tipos de endereço, e cada um responde uma pergunta diferente.

- **MAC**: qual placa, neste enlace. Tem 48 bits e é escrito como `02:00:00:00:00:02`. Só faz sentido entre vizinhos ligados no mesmo fio.
- **IP**: qual máquina, em qualquer lugar da rede. Tem 32 bits e é escrito como `10.0.0.2`. Vai no datagrama do começo ao fim do caminho.
- **Porta**: qual conversa dentro da máquina. web escuta na porta 80; a conexão de ana sai da 50000. Uma conexão é identificada pelos quatro números juntos: IP e porta de cada lado.

Estes são os endereços da rede de bolso:

```figure pocket-interfaces
r1 tem uma interface em cada rede: a eth0 na lan com ana e bia, a eth1 na wan com web, a eth2 para o provedor. Cada interface tem o seu IP e o seu MAC.
```

Repare que r1 tem três endereços IP e três MACs, um par por interface. Um roteador não tem “o” endereço: tem um em cada rede que ele liga.

## Na minha rede ou não?

O IP tem duas partes. Os primeiros bits dizem qual é a rede; o resto diz qual máquina dentro dela. Quantos bits são de rede é o **prefixo**, escrito depois de uma barra. Os hosts da rede de bolso usam /24: em `10.0.0.2/24`, os primeiros 24 bits, `10.0.0`, são a rede, e o `.2` é ana.

Antes de mandar qualquer datagrama, o host compara o prefixo do destino com o seu.

- ana para bia: `10.0.0.3` está na mesma rede. O próximo salto é a própria bia.
- ana para web: `192.168.7.10` está em outra rede. O próximo salto é o gateway, `10.0.0.1`, que é r1.

Aqui está o ponto que mais confunde no começo: **ana precisa do MAC de r1, e não do de web.** O datagrama continua endereçado a 192.168.7.10, mas o quadro que o carrega vai para 02:00:00:00:00:01. web não está na LAN; um quadro com o MAC dela ficaria rodando num fio onde ninguém tem esse endereço. Quem leva o datagrama até web é r1, num quadro novo, na wan.

## ARP: de IP para MAC

ana sabe o IP do próximo salto, mas o Ethernet só entrega por MAC. O ARP resolve isso com uma pergunta em broadcast e uma resposta direta. No cenário Handshake, a conversa começa assim:

```figure arp-before-syn
Em cada enlace, uma pergunta ARP para todos e uma resposta direta vêm antes do SYN: ana pergunta por r1, depois r1 pergunta por web. O SYN sai de ana em 2 ms e chega a web em 63 ms.
```

Enquanto a resposta não vem, o datagrama espera numa fila da interface. Depois, o par IP e MAC fica num cache por 30 s, e os próximos quadros saem na hora: os segmentos seguintes de ana levam 21 ms até web, contra os 63 ms do primeiro SYN.

A LAN da rede de bolso é um **hub**: todo quadro chega a todos os ligados nela. bia recebe o pedido de ana e aprende o MAC dela de graça, porque a interface aprende com todo ARP que ouve. A RFC 826 é mais contida: quem não é o alvo do pedido só atualiza uma entrada que já tinha, e não cria uma nova; esta pilha segue o CS 144 e guarda todas. Quadros endereçados a outro MAC chegam a bia e são ignorados. É o que acontece com a resposta de r1: ela passa por bia, mas vai endereçada ao MAC de ana, e a interface de bia descarta o quadro sem ler o ARP que ele leva. Por isso bia não aprende o MAC de r1. O mesmo vale ao contrário: no cenário Roteamento, ana precisa perguntar por 10.0.0.1 mesmo depois de bia ter perguntado a mesma coisa.

Um pedido sem resposta vale 5 s. Passado esse tempo, a interface desiste, descarta o que esperava e pergunta de novo no próximo datagrama.

## O roteador e o prefixo mais longo

r1 decide pela tabela de rotas. Cada rota diz: destinos com este prefixo saem por esta interface, para este próximo salto. Sem próximo salto, a rede está ligada direto e o próximo salto é o próprio destino.

```figure longest-prefix
A tabela de rotas de r1 diante de um destino: a rota casa quando os octetos fixos dela são iguais aos do destino, ∗ aceita qualquer número, e entre as que casam vence o prefixo mais longo.
```

O destino 192.168.7.10 casa com três rotas: a /0, que casa com tudo, a /16 e a /24. Vence a de **prefixo mais longo**, a /24, porque é a mais específica: quem cadastrou a /16 estava falando de um bloco grande, e quem cadastrou a /24 estava falando exatamente desta rede. A ordem de cadastro não importa, e a tabela de r1 está fora de ordem de propósito. Um roteador que fica com a primeira rota que casa manda o tráfego de web pela eth2, para o provedor.

Já 8.8.8.8 só casa com a /0. r1 manda pela eth2, e o ARP pergunta pelo MAC de 172.16.0.2, o próximo salto, e não de 8.8.8.8. Ninguém responde, e o SYN de ana fica na fila de r1 até o pedido vencer.

A cada salto, o roteador tira 1 do TTL. Um datagrama que chega com TTL 1 é descartado em vez de seguir com 0. Sem isso, uma tabela errada que mandasse datagramas em círculo encheria a rede para sempre.

## Para ver

Abra a Rede de bolso no cenário Roteamento. bia fala com web pela rota /24 enquanto ana tenta 8.8.8.8 pela rota padrão: o pedido ARP de r1 sai pela eth2 e se perde, porque não há ninguém do outro lado.
