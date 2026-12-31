
## Um número, várias caixas

Um byte vai até 255, e uma porta vai até 65.535. O número precisa ser cortado em bytes, e o corte é o mesmo do decimal: 50.000 é 195 × 256 + 80, então os dois bytes são 195 e 80, `c3 50`.

Falta a ordem. Pôr o 195 primeiro se chama **big-endian**, porque a ponta do número que vale mais vem primeiro, como escrevemos em decimal. Pôr o 80 primeiro é **little-endian**.

```figure number-bytes
Um número cortado em bytes, nas duas ordens. Arraste e veja qual byte muda primeiro; depois leia os bytes na ordem errada.
```

Lida na ordem errada, a porta 80 vira 20.480. Não há erro nem aviso: as duas são portas válidas, e a conexão apenas vai para um programa que não existe. O engano é tão comum que as portas 20480 e 47873 ainda aparecem em registros. São 80 e 443 lidas ao contrário.

## A rede escolheu uma

Todos os cabeçalhos deste curso mandam primeiro o byte que vale mais, e por isso o big-endian também se chama **ordem da rede**. A RFC 791 fixou isso em 1981. A vantagem é pequena, e o que conta é todo mundo fazer igual.

A maioria dos processadores escolheu a outra. Na memória de um Mac ou de um PC, 50.000 é `50 c3`. Um programa em C converte em cada fronteira, com funções chamadas `htons` e `ntohl`, e esquecer uma é um erro clássico. Em TypeScript mexemos nos bytes um a um, e a ordem fica escrita no código: `bytes[at] * 256 + bytes[at + 1]`.

## A placa escolheu a outra

No driver você vai encontrar as duas. O quadro que está no buffer é da rede, e é big-endian. As configurações que a placa mostra, como a MTU, são do computador, e no virtio são **little-endian**. O mesmo driver lê 1.500 como `05 dc` num lugar e como `dc 05` em outro.

Não há como descobrir olhando os bytes. `05 dc` é 1.500 ou 56.325, e os dois são números. Só a especificação diz, e por isso a primeira coisa a procurar numa delas é a ordem dos bytes.

