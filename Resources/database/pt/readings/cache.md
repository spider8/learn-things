## O preço de não estar na memória

Uma página que acabou de ser lida do disco está na memória, e guardá-la ali sai centenas de vezes mais barato do que pedi-la de novo. O lugar onde ficam as páginas usadas há pouco é o **cache**, e quem cuida dele é o **pager**. O resto do banco pede a página `n` ao pager e nunca sabe se ela veio da memória ou do disco.

O cache é pequeno. O SQLite usa por padrão uns 2 MB, 500 páginas de 4 KB; o `sqlite3` que vem com o macOS usa 2.000 páginas. O arquivo de um milhão de linhas da leitura anterior tem 24.388, então quase tudo fica de fora. Mas a parte 2 mostra que toda busca começa pelas mesmas páginas, as que guardam só chaves, e elas são 62. Uma busca que passa por 3 páginas acha as duas primeiras na memória e lê uma do disco.

## O que fica na memória

Quando o cache enche, uma página precisa sair para outra entrar. A escolha mais comum é a **LRU**, *least recently used*: sai a que está há mais tempo sem ser usada. É a localidade outra vez, agora no tempo: a página pedida há pouco tem mais chance de ser pedida de novo.

Toda mudança é feita na cópia que está na memória. Uma página mudada e ainda não gravada está **suja**, e ela é a única que tem o dado certo, porque o disco ainda tem a versão velha. Daí a exceção à LRU. Uma página limpa pode ser esquecida, já que basta lê-la de novo; uma suja precisa ser gravada antes de sair.

```figure page-cache
Um cache de três páginas, pedido a pedido: quem sai é a usada há mais tempo, menos quando está suja.
```

O cache também poupa gravações. Cem mudanças na mesma página entre um `flush()` e outro viram uma gravação só. No banco de bolso, uma página suja nunca sai antes do `flush()`, e se todas estiverem sujas o cache passa do tamanho combinado em vez de perder uma mudança.

## Quando o cache não ajuda

Uma **varredura** lê a tabela inteira, do começo ao fim. Se a tabela não cabe no cache, cada página nova expulsa a mais antiga, que é justamente a primeira que a próxima varredura vai pedir.

```figure cache-vs-scan
A mesma varredura repetida com 3 e com 4 lugares: com um lugar a menos, nenhum pedido acha a página na memória.
```

Faltar um lugar não custa uma leitura a mais: custa todas. E o estrago não fica só na varredura, porque ela expulsa também as páginas que as outras consultas estavam usando. Alguns bancos se protegem disso. O PostgreSQL, por exemplo, dá a uma varredura grande um anel pequeno de lugares, que ela reaproveita, e deixa o resto do cache em paz.

## Quem decide quando gravar

Duas perguntas dizem como um banco usa o cache para gravar, e cada resposta cobra um preço numa queda de energia. A primeira é se uma página suja pode ir para o disco **antes** de a mudança estar confirmada. Se pode, o que os livros chamam de *steal*, uma mudança maior que a memória é possível. Mas uma queda no meio deixa no arquivo pedaços do que nunca foi confirmado, e o banco precisa saber **desfazer**.

A segunda é se confirmar uma mudança obriga a gravar na hora todas as páginas dela. Se não obriga, o *no-force*, confirmar é rápido. Mas uma queda logo depois perde páginas que só estavam na memória, e o banco precisa saber **refazer**.

O banco de bolso, até a parte 3, escolhe o lado que parece seguro nas duas: a página suja espera o `flush()`, e o `flush()` grava todas. Só que gravar três páginas são três gravações, e a luz pode acabar depois da primeira. O arquivo fica com uma conta debitada e a outra não creditada, e nada nele diz o que faltou. É esse o problema da parte 4, e a resposta dela é um log.

## Páginas que ninguém usa

Uma página que ficou vazia também é assunto do pager. O arquivo não encolhe, porque tirar uma página do meio mudaria o número de todas as seguintes, e há árvores inteiras apontando para elas. A página vai para a **lista de livres**, e o próximo pedido de página nova sai dali antes de o arquivo crescer.

A lista não gasta espaço nenhum, porque mora dentro das próprias páginas livres. Algumas delas são **troncos**: um tronco guarda o número do próximo tronco e os números de até 1.016 outras páginas livres, as **folhas** da lista. O conteúdo das folhas não importa mais. O cabeçalho do arquivo guarda o número do primeiro tronco e quantas páginas livres existem ao todo.

É por isso que apagar metade de uma tabela não diminui o arquivo. O espaço fica reservado para as próximas inserções. No modo padrão do SQLite, só o `VACUUM`, que reescreve o arquivo inteiro, o devolve ao disco.
