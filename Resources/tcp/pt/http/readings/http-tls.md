## O que qualquer um no caminho vê

Entre ana e web há um roteador, r1, e tudo passa por ele. Na rede de bolso você abre qualquer quadro na tela e lê o pedido inteiro: o caminho, os cookies, a senha de um formulário. Quem controla r1 lê a mesma coisa, e numa rede de verdade há vários r1: o Wi-Fi do café, o provedor, cada roteador no meio.

Ler é o de menos. r1 também pode **trocar** bytes. O checksum do TCP não impede: ele foi feito contra defeito, e não contra gente, e quem troca um byte refaz a soma. E r1 pode **fingir** que é web. O IP de destino é só um número no pacote; quem responder primeiro com ele é acreditado. Na rede local nem é preciso ser o roteador: basta responder ao ARP dos outros.

## Três garantias

O **TLS** é uma camada entre o TCP e o HTTP. O HTTP escreve os mesmos bytes de sempre, o TLS os cifra e entrega ao TCP, e do outro lado faz o contrário. HTTPS é isso: HTTP, sem mudar nada, dentro do TLS, na porta 443. Ele dá uma garantia contra cada ataque:

| Garantia | O que quer dizer | Contra |
|---|---|---|
| **Confidencialidade** | só as duas pontas leem | r1 que lê |
| **Integridade** | um byte trocado é percebido, e a conexão cai | r1 que altera |
| **Autenticidade** | do outro lado está mesmo web | r1 que finge |

As duas primeiras precisam de uma chave que só ana e web conheçam. A terceira precisa de outra coisa, e sem ela as duas primeiras não valem nada: de que adianta uma conversa secreta com r1?

## Combinar uma chave em público

ana e web nunca se falaram, e tudo o que disserem passa por r1. Mesmo assim dá para terminarem com um número que r1 não conhece. O truque é uma conta fácil de fazer e difícil de desfazer, e chama-se **Diffie-Hellman**.

Os dois usam os mesmos números públicos, aqui 5 e 23. ana sorteia um segredo, 6, e manda 5⁶ mod 23 = **8**. web sorteia 15 e manda 5¹⁵ mod 23 = **19**. Agora cada um eleva o que recebeu ao próprio segredo: ana faz 19⁶ mod 23 = **2**, e web faz 8¹⁵ mod 23 = **2**. É o mesmo número, porque nos dois casos a conta é 5 elevado a 6 × 15.

```figure dh-exchange
Escolha os segredos: os dois lados chegam à mesma chave, e r1 só vê passar os números do meio.
```

r1 viu 5, 23, 8 e 19. Para achar a chave, precisa descobrir a que potência 5 foi elevado para dar 8. Com números deste tamanho ele testa todos; com os de verdade, de 256 bits numa curva elíptica, testar todos levaria mais que a idade do universo. Os segredos são sorteados a cada conexão e jogados fora no fim. Por isso, quem gravou a conversa hoje e roubar o servidor no ano que vem continua sem lê-la.

## Quem está do outro lado

Sobra um furo. r1 pode fazer o Diffie-Hellman com ana, no lugar de web, e outro com web, no lugar de ana. Fica com as duas chaves, lê tudo e repassa. A conta não diz com quem foi feita.

É para isso que serve o **certificado**: um documento que diz "a chave pública de web é esta", assinado por uma **autoridade certificadora**, alguém em quem ana já confia. O navegador e o sistema trazem uma lista de mais de cem dessas autoridades. Quase sempre há um intermediário: a autoridade assina o certificado dele, e ele assina o de web. É a **cadeia**.

ana confere quatro coisas:

- a cadeia de assinaturas chega a uma autoridade da lista;
- o nome no certificado é o que ela pediu, e não outro;
- hoje está dentro do prazo;
- quem mandou o certificado tem a chave privada desse certificado: web assina a conversa até ali (o `CertificateVerify`), e ana confere a assinatura com a chave pública do certificado.

O certificado é público, e r1 pode copiá-lo. O que ele não pode é assinar com a chave privada de web. Se qualquer conferência falha, a conexão cai antes de o pedido sair, e é essa a tela de aviso do navegador. Clicar em "continuar mesmo assim" é abrir mão da terceira garantia, e com ela das outras duas.

```figure tls-handshake
O aperto de mãos visto pelos três. No TLS 1.3, depois do `ServerHello`, r1 só vê tamanhos.
```

## A conta das idas e voltas

A segurança custa tempo antes do primeiro byte. Com 42 ms de ida e volta:

| | Idas e voltas | Primeiro byte |
|---|---|---|
| **HTTP** puro | 2 | 84 ms |
| **TLS 1.2** | 4 | 168 ms |
| **TLS 1.3** | 3 | 126 ms |
| **QUIC** | 2 | 84 ms |
| **QUIC** com 0-RTT | 1 | 42 ms |

O TLS 1.3 (RFC 9846) tirou uma volta do 1.2 com uma aposta: ana já manda a metade dela da chave no `ClientHello`, supondo a curva que web vai escolher. Quase sempre acerta. Quando erra, web pede outra, e a volta poupada volta a ser paga. O QUIC tira mais uma, porque faz o aperto de mãos do transporte junto com o do TLS.

É por conexão nova que se paga, e por isso as conexões que ficam abertas valem mais ainda com TLS. Com seis conexões do HTTP/1.1, são seis apertos de mãos cifrados; com uma do HTTP/2, um. A cifra em si quase não pesa: os processadores têm instruções próprias para ela.

A mesma conversa escolhe a versão do HTTP. No `ClientHello` vai uma lista, a extensão **ALPN**: `h2, http/1.1`. web responde com uma delas, e o HTTP/2 começa sem gastar uma volta para perguntar.

## O que o TLS não esconde

r1 continua vendo com quem ana fala (os IPs e as portas), quando, e o tamanho de cada mensagem. Só pelo tamanho às vezes dá para saber que página foi aberta.

E ele costuma ver o **nome** do site. Um IP atende muitos sites, e web precisa saber qual certificado mandar antes de existir uma chave; por isso o nome vai às claras no `ClientHello`, num campo chamado SNI. Uma extensão de 2026, a ECH (RFC 9849), cifra esse pedaço com uma chave que o site publica no DNS, e ainda é pouco usada.

O cadeado também não diz que o site é honesto. Ele diz que você está falando com o dono daquele nome. Um site de golpe tem certificado, e o cadeado dele é igual aos outros.

## Para ver

O `curl -v` mostra as mensagens da figura, na ordem (o resto da saída foi cortado):

```console
$ curl -v --http1.1 https://example.com/
* ALPN: curl offers http/1.1
* (304) (OUT), TLS handshake, Client hello (1):
* (304) (IN), TLS handshake, Server hello (2):
* (304) (IN), TLS handshake, Unknown (8):
* (304) (IN), TLS handshake, Certificate (11):
* (304) (IN), TLS handshake, CERT verify (15):
* (304) (IN), TLS handshake, Finished (20):
* (304) (OUT), TLS handshake, Finished (20):
* SSL connection using TLSv1.3 / AEAD-CHACHA20-POLY1305-SHA256 / [blank] / UNDEF
* ALPN: server accepted http/1.1
```

O `Unknown (8)` é o `EncryptedExtensions`, que esta versão do `curl` não sabe nomear. Para ver a volta a mais do TLS 1.2, compare os tempos. Aqui a rede tinha uns 47 ms de ida e volta:

```console
$ curl -s --http1.1 -o /dev/null -w 'tcp %{time_connect}  tls %{time_appconnect}\n' https://example.com/
tcp 0.045587  tls 0.095167
$ curl -s --http1.1 --tls-max 1.2 -o /dev/null -w 'tcp %{time_connect}  tls %{time_appconnect}\n' https://example.com/
tcp 0.046535  tls 0.141308
```

E `https://expired.badssl.com` existe para mostrar uma recusa: o certificado venceu, e o `curl` desliga antes de mandar o pedido.
