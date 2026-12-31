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

Por que não um endereço só? O MAC é **plano**: a placa sai de fábrica com ele, e ele não diz onde a placa está. Se a entrega no mundo todo fosse por MAC, cada roteador precisaria de uma linha para cada placa que existe. O IP é **hierárquico**: os primeiros bits dizem a rede, e uma única rota para `192.168.0.0/16` resume 65.536 endereços. O contrário também não funciona. Uma placa recém-ligada ainda não tem IP, e o que ela compara com cada quadro que passa é o MAC. Os dois se completam: o IP diz para onde o datagrama vai, e o MAC diz qual vizinho pega o quadro agora.

## Na minha rede ou não?

O IP tem duas partes. Os primeiros bits dizem qual é a rede; o resto diz qual máquina dentro dela. Quantos bits são de rede é o **prefixo**, escrito depois de uma barra. Os hosts da rede de bolso usam /24: em `10.0.0.2/24`, os primeiros 24 bits, `10.0.0`, são a rede, e o `.2` é ana.

Antes de mandar qualquer datagrama, o host compara o prefixo do destino com o seu.

- ana para bia: `10.0.0.3` está na mesma rede. O próximo salto é a própria bia.
- ana para web: `192.168.7.10` está em outra rede. O próximo salto é o gateway, `10.0.0.1`, que é r1.

Aqui está o ponto que mais confunde no começo: **ana precisa do MAC de r1, e não do de web.** O datagrama continua endereçado a 192.168.7.10, mas o quadro que o carrega vai para 02:00:00:00:00:01. web não está na LAN; um quadro com o MAC dela ficaria rodando num fio onde ninguém tem esse endereço. Quem leva o datagrama até web é r1, num quadro novo, na wan.

## ARP: de IP para MAC

ana sabe o IP do próximo salto, mas o Ethernet só entrega por MAC. O ARP resolve isso com uma pergunta em broadcast e uma resposta direta. No cenário Handshake, a conversa começa assim:

```figure arp-before-syn
O primeiro SYN espera duas perguntas ARP. Reproduza e olhe a tabela e a fila de cada interface; depois mande o segmento seguinte.
```

Enquanto a resposta não vem, o datagrama espera numa fila da interface. Depois, o par IP e MAC fica num cache por 30 s, e os próximos quadros saem na hora: os segmentos seguintes de ana levam 21 ms até web, contra os 63 ms do primeiro SYN.

A LAN da rede de bolso é um **hub**: todo quadro chega a todos os ligados nela. bia recebe o pedido de ana e aprende o MAC dela de graça, porque a interface aprende com todo ARP que ouve. A RFC 826 é mais contida: quem não é o alvo do pedido só atualiza uma entrada que já tinha, e não cria uma nova; esta pilha segue o CS 144 e guarda todas. Quadros endereçados a outro MAC chegam a bia e são ignorados. É o que acontece com a resposta de r1: ela passa por bia, mas vai endereçada ao MAC de ana, e a interface de bia descarta o quadro sem ler o ARP que ele leva. Por isso bia não aprende o MAC de r1. O mesmo vale ao contrário: no cenário Roteamento, ana precisa perguntar por 10.0.0.1 mesmo depois de bia ter perguntado a mesma coisa.

Uma rede com fio de hoje quase nunca tem hub. No lugar dele há um **switch**, que lê a origem de cada quadro e anota em qual porta mora aquele MAC. Quando já conhece o destino, ele manda o quadro só por aquela porta; o broadcast e o destino desconhecido continuam saindo por todas. Com um switch na lan, bia ouviria a pergunta de ana e nem veria a resposta de r1.

O ARP não confere quem responde. Qualquer vizinho pode dizer “10.0.0.1 sou eu”, e ana passa a entregar a ele tudo o que mandaria para r1. O ataque se chama **ARP spoofing**, e funciona também com switch. É uma das razões para cifrar a conversa de ponta a ponta, como o TLS faz: a rede local não garante nada sobre quem está nela.

Um pedido sem resposta vale 5 s. Passado esse tempo, a interface desiste, descarta o que esperava e pergunta de novo no próximo datagrama. É o caso “Ninguém responde” da figura.

## O roteador e o prefixo mais longo

r1 decide pela tabela de rotas. Cada rota diz: destinos com este prefixo saem por esta interface, para este próximo salto. Sem próximo salto, a rede está ligada direto e o próximo salto é o próprio destino.

O prefixo conta **bits**, e não números entre pontos. Com /24 as duas contas coincidem, porque 24 bits são três números inteiros. Com 172.16.0.0/12 não: os 12 bits fixos são os 8 do 172 e só os 4 primeiros do 16, e os outros 20 são livres. O bloco vai de 172.16.0.0 a 172.31.255.255.

| Destino | Primeiros 12 bits | Bits que diferem | Casa com 172.16.0.0/12? |
|---|---|---|---|
| 172.31.255.254 | `10101100 0001` | nenhum | sim |
| 172.32.0.1 | `10101100 0010` | 11 e 12 | não |
| 172.15.255.255 | `10101100 0000` | 12 | não |

Em código, a comparação é uma linha: `(destination ^ prefix) >>> (32 - n) === 0`. O XOR deixa 1 em cada bit que difere, e o deslocamento joga fora os bits livres. Para os três destinos da tabela sobram 0, 3 e 1, e só o 0 casa. O /0 precisa ser tratado à parte: ele casa com tudo, mas em JavaScript deslocar 32 bits é o mesmo que deslocar 0, e a conta compararia o endereço inteiro.

```figure longest-prefix
O destino contra cada rota, bit a bit. Mude os bits do destino ou desligue uma rota: vence a que casa com mais bits fixos.
```

O destino 192.168.7.10 casa com três rotas: a /0, que casa com tudo, a /16 e a /24. Vence a de **prefixo mais longo**, a /24, porque é a mais específica: quem cadastrou a /16 estava falando de um bloco grande, e quem cadastrou a /24 estava falando exatamente desta rede. A ordem de cadastro não importa, e a tabela de r1 está fora de ordem de propósito. Um roteador que fica com a primeira rota que casa manda o tráfego de web pela eth2, para o provedor.

Já 8.8.8.8 só casa com a /0. r1 manda pela eth2, e o ARP pergunta pelo MAC de 172.16.0.2, o próximo salto, e não de 8.8.8.8. Ninguém responde, e o SYN de ana fica na fila de r1 até o pedido vencer.

A cada salto, o roteador tira 1 do TTL. Um datagrama que chega com TTL 1 é descartado em vez de seguir com 0. Sem isso, uma tabela errada que mandasse datagramas em círculo encheria a rede para sempre.

r1 descarta calado, como no CS 144. Um roteador de verdade avisa a origem com uma mensagem **ICMP**, o protocolo de avisos do IP: *Time Exceeded* quando o TTL acaba, *Destination Unreachable* quando não há rota. O programa `traceroute` descobre o caminho provocando o primeiro aviso de propósito, e ele aparece no último capítulo desta parte.

A tabela de r1 já veio pronta, mas num roteador de verdade cada linha tem uma de três origens. A rota **conectada** nasce com o IP da interface: quem configura 10.0.0.1/24 na eth0 já disse que 10.0.0.0/24 está ali. A **estática** é escrita por uma pessoa, e a rota padrão costuma ser assim. A **aprendida** chega de outros roteadores por um protocolo: o OSPF dentro de uma organização, o BGP entre uma e outra.

## Para ver

Abra a Rede de bolso no cenário Roteamento. bia fala com web pela rota /24 enquanto ana tenta 8.8.8.8 pela rota padrão: o pedido ARP de r1 sai pela eth2 e se perde, porque não há ninguém do outro lado.
