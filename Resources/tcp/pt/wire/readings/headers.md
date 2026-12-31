
## A posição é tudo

Na rede de bolso, um quadro é um objeto, e `frame.dst` tem nome. No cabo esse nome não existe. Há uma lista de bytes, e o acordo de que os seis primeiros são o destino.

Abaixo estão três quadros que saíram do computador de ana ou chegaram a ele no caminho completo. Clique num byte para ver a que campo ele pertence:

```figure frame-bytes
Quadros reais do caminho completo, com cada camada numa cor. Clique num byte para ver o campo dele, quanto vale e para que serve.
```

Cada camada lê o cabeçalho dela e passa o resto adiante sem abrir. Para o Ethernet, o pacote IPv4 é só carga. Quem diz como abri-la é um campo da camada de baixo: o **tipo** do quadro, `0x0800` para IPv4 e `0x0806` para ARP, e o **protocolo** do pacote, 1 para ICMP, 6 para TCP e 17 para UDP. Sem esses números, quem recebeu os bytes teria que adivinhar.

## Onde acaba

Saber onde um cabeçalho começa é fácil: logo depois do anterior. Saber onde o conteúdo **acaba** exige mais cuidado, e cada protocolo resolve do seu jeito.

- O Ethernet não diz. A placa sabe quantos bytes chegaram e é só.
- O IPv4 tem o tamanho total, em bytes, e o do cabeçalho, em palavras de 4.
- O UDP tem um tamanho próprio, que repete o que o IP já disse.
- O TCP tem só o tamanho do cabeçalho. Os dados são o que sobra do pacote IP.

A primeira linha é a que causa problema. O Ethernet não leva menos de 46 bytes de carga, e completa com zeros. Um segmento TCP sem dados ocupa 40 bytes com o cabeçalho IP, então 6 zeros vão junto. Quem toma "o resto do quadro" como dados entrega 6 bytes zero à aplicação, no meio de uma página.

E todo tamanho que chega precisa ser conferido. Ele pode ser maior que o que veio, porque o pacote foi cortado, ou menor que o próprio cabeçalho, porque alguém o montou para quebrar o seu programa.

## Uma soma para quatro protocolos

IPv4, ICMP, UDP e TCP usam a mesma conta para notar bytes estragados. Some os bytes de dois em dois, como números de 16 bits. O que passa de 16 bits volta para o começo e é somado de novo. No fim, vire todos os bits.

Quem recebe não precisa apagar o campo e comparar. Somar tudo, **com o checksum dentro**, dá dezesseis uns se nada mudou.

O que varia é o que entra na soma:

| Protocolo | O que a soma cobre | Zero no campo |
|---|---|---|
| IPv4 | só os 20 bytes do cabeçalho dele | é um valor como outro |
| ICMP | a mensagem inteira | é um valor como outro |
| UDP | pseudocabeçalho, cabeçalho e dados | "não calculei" |
| TCP | pseudocabeçalho, cabeçalho e dados | é um valor como outro |

O **pseudocabeçalho** não é enviado. São os dois IPs, o protocolo e o tamanho, que entram na soma para que um segmento entregue ao computador errado não confira lá. O capítulo O que um TCP real tem a mais mostra o que essa soma deixa passar.

## O que um roteador refaz

Um pacote de ana para web é o mesmo de ponta a ponta, menos por alguns bytes. Em cada roteador o quadro é jogado fora e outro é feito, com MACs novos. O TTL perde 1, e por causa dele o checksum do IP é refeito. O do TCP não é tocado, porque o TTL não está nele. Nenhum roteador precisa olhar os dados.

