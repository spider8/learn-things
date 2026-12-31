
## Um pacote pergunta, outro responde

O TCP gasta três segmentos antes do primeiro byte útil. Para uma pergunta que cabe num pacote, é demais. O ICMP e o UDP dispensam a conexão: um pacote vai e, com sorte, outro volta.

A sorte é problema de quem programa. Nada garante que a pergunta chegou nem que a resposta vai chegar, então quem pergunta precisa de três coisas: um **número** na pergunta, para reconhecer a resposta; um **relógio**, para saber quando parar de esperar; e licença para perguntar de novo, porque a primeira pergunta pode ter sido respondida e só a resposta ter se perdido.

## Ping

Um ping é uma mensagem ICMP de tipo 8, e a resposta é a mesma mensagem com tipo 0. O identificador diz qual programa perguntou e a sequência diz qual das perguntas dele é. Os dados voltam como foram, e muitos programas escrevem ali a hora da saída, para não ter que guardá-la.

Quem responde é o sistema, não um programa. Então um ping que volta prova que o pacote chegou ao computador e que o computador está ligado. Não prova que o servidor web dali está vivo. E um ping que não volta pode só ter sido jogado fora por um firewall.

## Um mapa feito de erros

Todo roteador tira 1 do TTL, e o que o leva a zero joga o pacote fora e escreve para quem mandou: ICMP tipo 11, tempo esgotado. A mensagem vem assinada com o endereço do roteador.

O traceroute se aproveita disso. Manda um ping com TTL 1, que morre no primeiro roteador. Depois um com TTL 2, e assim por diante, até a resposta ser a do próprio destino. No caminho completo, **Traceroute** encontra r1, r2 e web, um por ping.

Como ana sabe qual ping morreu? O erro vem de r1, não de web, e r1 não sabe o que é um ping. Mas todo erro ICMP **cita** o começo do pacote que o causou: o cabeçalho IP dele e os 8 primeiros bytes depois. Num ping, esses 8 bytes são exatamente o cabeçalho ICMP, com o identificador e a sequência. No TCP e no UDP, os 4 primeiros são as portas. É o bastante para achar quem deve ser avisado.

## Nomes

Ninguém digita 192.168.7.10. O **DNS** transforma nomes em endereços, e a pergunta vai num datagrama UDP para a porta 53.

O nome não viaja com pontos. Cada parte vai depois de um byte com o tamanho dela, e um zero encerra. E como a resposta repete o nome da pergunta em cada registro, há um jeito de economizar: dois bytes que querem dizer "o resto está ali".

```figure dns-name
Uma resposta do DNS com um endereço. Avance passo a passo para ver como um programa anda pelos nomes e para onde o ponteiro vai.
```

O ponteiro se reconhece pelos dois primeiros bits, os dois ligados. Isso é possível porque o tamanho de uma parte vai até 63, e num tamanho esses dois bits estão sempre desligados.

Um programa que só quer o endereço não precisa seguir o ponteiro. Precisa saber que o nome acaba ali, dois bytes depois. Cada registro traz o tamanho dos dados dele, e é isso que permite pular um tipo desconhecido: quando o IPv6 chegou, os programas antigos continuaram funcionando, saltando registros que nunca tinham visto.

## A resposta de outra pessoa

A resposta do DNS vem num datagrama, e qualquer um pode mandar um datagrama. Se chega um com a porta certa e o `id` certo, o programa acredita. Para quem não está no caminho e não consegue ler a pergunta, só resta adivinhar os 16 bits do `id` e a porta de origem, e por isso os programas sorteiam os dois. Para quem está no caminho não há o que adivinhar. A proteção então é assinar as respostas, como faz o DNSSEC, ou cifrar a conversa, como faz o DNS sobre HTTPS.

