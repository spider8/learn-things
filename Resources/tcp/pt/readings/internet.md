## O caminho não é um fio

A rede de bolso tem um roteador, e nela qualquer endereço alcança qualquer outro. Entre a sua casa e um servidor há uma dezena de roteadores, ou mais, e quase nenhum é seu. Eles não abrem o envelope do TCP, com uma exceção, mas mudam o que você precisa saber para entender uma conexão que falha. Este capítulo mostra o que o caminho faz com os seus datagramas.

## Uma casa inteira atrás de um endereço

O IPv4 tem 2³² endereços, uns 4,3 bilhões, e há mais aparelhos do que isso. A saída foi separar blocos que qualquer rede pode usar por dentro, sem pedir a ninguém: `10.0.0.0/8`, `172.16.0.0/12` e `192.168.0.0/16` (RFC 1918). O preço é que eles se repetem em milhões de casas, e nenhum roteador da internet sabe levar a eles. O 10.0.0.2 de ana consegue mandar um SYN para fora, mas a resposta não teria para onde voltar.

O roteador da casa resolve isso com o **NAT** (*network address translation*). Ele tem um endereço público, digamos 203.0.113.5, e troca a origem de cada datagrama que sai pela dele. Trocar só o IP não basta: se ana e bia usam as duas a porta 50000, as respostas chegariam iguais, e o roteador não saberia a quem entregar. Então ele troca também a **porta**, e anota numa tabela uma linha por conversa.

```figure nat-table
Duas conversas com a mesma porta saem com portas diferentes. Tente entrar de fora: sem linha na tabela, não há para quem entregar.
```

Esta é a exceção: para trocar a porta, o roteador precisa abrir o envelope do TCP, que não era dele. O checksum do TCP cobre as portas e os endereços IP, então ele refaz esse também, além do checksum do IP.

A tabela tem duas consequências que aparecem no dia a dia. Só quem está dentro começa uma conversa, porque a linha nasce no primeiro datagrama que sai. Quem quer um servidor em casa escreve uma linha fixa à mão, o **redirecionamento de portas**. E uma linha sem tráfego é apagada depois de um tempo. A conexão parada morre ali sem FIN nem RST, e as duas pontas só descobrem quando tentam falar; por isso programas que ficam muito tempo em silêncio mandam um sinal de vida de vez em quando.

## Quem avisa quando algo dá errado

O IP não promete entrega, mas tem um jeito de reclamar. O **ICMP** viaja dentro de um datagrama IP, como o TCP, e leva um tipo, um código e o começo do datagrama que causou o problema. Esse começo inclui as portas, e é assim que ana sabe qual das suas conversas falhou. *Destination Unreachable* diz que não há como chegar, *Time Exceeded* diz que o TTL acabou, e o par *Echo* e *Echo Reply* é o que o `ping` usa.

O `traceroute` faz do segundo uma ferramenta. Ninguém guarda o caminho de um datagrama, então ele provoca um aviso de cada roteador: manda um datagrama com TTL 1, depois outro com 2, depois 3. Quem descarta tem de avisar, e o aviso traz o endereço de quem o mandou.

```figure traceroute-ttl
Suba o TTL de um em um: cada roteador que descarta diz quem é.
```

O último passo precisa de outro aviso, porque o destino não descarta por TTL. O `traceroute` do Mac manda UDP para uma porta em que ninguém deve estar escutando, a partir da 33434, e o destino responde *Port Unreachable*. Leia a saída com cuidado. Uma linha com `*` é um roteador que não quis avisar, e não uma queda. Um roteador que demora mais que o seguinte só atende os avisos por último, depois de encaminhar o tráfego dos outros.

## Quando o envelope não passa na porta

Cada enlace tem a sua MTU, o maior datagrama que ele carrega. No Ethernet são 1.500 bytes, mas um túnel de VPN costuma aceitar uns 1.420, porque o resto é ocupado pelo envelope do próprio túnel. O que acontece quando um datagrama de 1.500 chega a esse enlace?

O IPv4 permite que o roteador o parta em **fragmentos**, cada um com o seu cabeçalho IP. Dos 1.480 bytes de conteúdo, 1.400 vão no primeiro e 80 no segundo, e só o destino junta os dois. Funciona, mas sai caro: se um fragmento se perde, o datagrama inteiro está perdido, e o TCP retransmite tudo.

Por isso o TCP prefere descobrir o tamanho certo. Ele marca os datagramas com o bit **DF** (*don't fragment*), que proíbe partir. O roteador que não consegue passar um deles o descarta e avisa por ICMP, com a MTU do enlace seguinte (RFC 1191). ana lê 1.420, desconta 40 de cabeçalhos e passa a mandar segmentos de 1.380 bytes. O IPv6 só funciona assim: nele nenhum roteador fragmenta.

O mecanismo depende do aviso, e há firewalls que descartam todo ICMP por precaução. O resultado é uma falha difícil de reconhecer. O handshake passa, porque os segmentos dele são pequenos, o pedido curto passa, e o primeiro segmento cheio some sem aviso. ana retransmite o mesmo tamanho até desistir. Uma conexão que abre e trava logo no primeiro pedaço grande quase sempre é isso.

## Dois serviços que vêm antes do SYN

ana já sabia o próprio endereço e o de web, porque a rede de bolso escreve os dois no código. O seu computador descobre ambos perguntando.

O **DHCP** responde quem sou eu. Um computador que acaba de entrar na rede não tem IP, então manda um *DHCPDISCOVER* de 0.0.0.0 para 255.255.255.255, o endereço de todos. O servidor, em casa quase sempre o roteador, oferece um IP com *DHCPOFFER*, o computador o pede com *DHCPREQUEST* e recebe um *DHCPACK*. Junto vêm a máscara, a rota padrão, o servidor de DNS e um prazo, depois do qual é preciso renovar.

O **DNS** responde onde está o outro. Ele transforma `example.com` num IP, quase sempre com uma pergunta e uma resposta em UDP, na porta 53. Nenhum servidor sabe todos os nomes: a raiz indica quem cuida de `.com`, que indica quem cuida de `example.com`. Cada resposta diz por quantos segundos pode ser guardada, e é essa memória que evita refazer o caminho. Sem ela, um site novo custa pelo menos uma ida e volta antes do primeiro SYN.

## Para ver

No Terminal, `ipconfig getifaddr en0` mostra o endereço do seu Mac no Wi-Fi, que deve estar num dos três blocos privados. Depois rode `traceroute -n example.com`: a primeira linha é o seu r1, e as seguintes são de roteadores que não conhecem o endereço que você acabou de ver.
