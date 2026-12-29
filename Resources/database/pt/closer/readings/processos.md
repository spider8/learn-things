## O que processos conseguem dividir

Na parte 4 as conexões moravam num programa só, e a lista de leitores e o escritor eram campos de um objeto `Wal`. Dois processos não conseguem dividir um objeto. Cada um tem a própria memória, e o sistema operacional cuida para que continue assim. O que eles conseguem dividir é um arquivo, e duas coisas que vêm com arquivos:

- **Memória mapeada de um arquivo.** O `mmap` põe os bytes de um arquivo na memória de um processo. Quando dois processos mapeiam o mesmo arquivo, o byte que um grava é o byte que o outro lê, na hora, sem `write` nem `read`. É memória compartilhada com um nome no disco.
- **Travas em bytes de um arquivo.** O `fcntl` com `F_SETLK` trava um intervalo de bytes, compartilhado ou exclusivo, e responde na hora se conseguiu. A trava pertence ao processo, e o sistema a solta quando o processo termina, mesmo quando ele cai.

O SQLite monta com essas duas coisas tudo o que um banco em WAL precisa entre processos. O arquivo é o `-shm`, ao lado do `-wal`. Ele nunca passa por sync e nunca faz falta depois de uma queda: o primeiro processo que abre o banco de novo o reconstrói a partir do `-wal`. Por isso ele pode usar a ordem de bytes da máquina, little-endian num Mac, e não custa nada gravá-lo.

## O -shm byte a byte

O `-shm` cresce em blocos de 32.768 bytes. Cada um cobre 4.096 quadros do log, menos o bloco 0, que cobre 4.062 porque também guarda o cabeçalho. O bloco 0 começa com o que todo processo lê primeiro:

```figure shm-first-bytes
Os primeiros 136 bytes do -shm: o cabeçalho duas vezes, com contador de mudanças, quadros, páginas, somas e sais; depois o backfill, as cinco marcas de leitura e nove bytes de trava. Os cinzas guardam a versão do formato, dois sinais e o tamanho da página; as peças do curso não usam os tracejados.
```

Depois disso, cada bloco é um índice dos seus quadros: o número da página de cada quadro, em ordem, e uma tabela de hash de 8.192 vagas de dois bytes que vai de uma página às posições dela na lista. Um leitor que procura a página 7 calcula o hash, `(7 × 383) & 8191`, anda pelas vagas dali até a primeira vazia, e fica com o quadro mais novo cuja entrada na lista diz 7. Duas consultas a um vetor, onde o `walFind` da parte 4 percorria um mapa montado na memória.

```figure shm-hash-probe
Achar a página 7 no -shm: a conta dá a vaga, as seguintes guardam as repetições, e a primeira vazia encerra.
```

Num log em que os quadros 1 a 4 guardam as páginas 7, 2, 7 e 7.814, a conta da página 7 dá a vaga 2.681. O quadro 3, com a mesma página, acha essa vaga ocupada e vai para a 2.682. A página 7.814 calcula justamente a 2.682 e acaba na 2.683. Quem procura a página 7 passa pelas três, e só a lista diz que a terceira é de outra página.

## Um cabeçalho que ninguém trava

Toda transação começa lendo o cabeçalho, para saber até onde vai o log. Se isso pedisse uma trava, cada leitor esperaria os outros. Então ninguém o trava. O escritor grava a cópia 2 primeiro, depois a cópia 1. O leitor lê a cópia 1, depois a cópia 2, e só as aceita se forem iguais e a soma dos primeiros 40 bytes estiver certa. Um leitor que pegou o escritor no meio vê duas cópias diferentes, e lê de novo.

```figure header-two-copies
O leitor confere duas cópias que o escritor grava na ordem contrária: se pegou o escritor no meio, elas são diferentes.
```

Isso supõe que os outros processos veem as gravações na ordem em que foram feitas. Um processador ARM, como o dos Macs, não promete isso: duas gravações em endereços diferentes podem aparecer trocadas para outro núcleo. Quem impõe a ordem é uma **barreira de memória**, uma instrução que faz tudo o que foi gravado antes dela aparecer antes do que vier depois. O SQLite usa uma entre as duas cópias, na gravação e na leitura.

O motor do laboratório põe a dele em volta das suas peças: antes do `shmWriteHeader` e depois do `shmReadHeader`. As cópias a soma já protege. O perigo está no resto do índice: sem a barreira, um leitor poderia ver o cabeçalho novo antes das entradas que ele anuncia, não achar a página no log e ler do arquivo do banco uma versão que já mudou.

Os sais do cabeçalho são copiados byte a byte do cabeçalho do `-wal`, e por isso continuam big-endian num arquivo little-endian. É o único lugar onde as duas ordens de bytes se encontram, e um teste desta parte passa os 96 bytes de um `-shm` de verdade do `sqlite3` pelo seu `shmReadHeader`.

## As marcas dos leitores

Um snapshot na parte 4 era um número, o quadro onde o log terminava quando ele começou. Entre processos esse número precisa ficar num lugar que o checkpoint enxergue, e o checkpoint precisa saber se alguém ainda o usa. Isso é uma **marca de leitura**: um de cinco números no `-shm`, cada um com o próprio byte de trava. Um leitor segura a trava da sua marca compartilhada até terminar.

São só cinco, então os leitores as dividem. Um leitor que precisa do quadro 9 pega uma marca que já diz 9, se houver; senão, sobe até 9 uma marca que ninguém segura, o que pede a trava dela exclusiva por um instante; e quando todas estão seguras em outros valores, ele se contenta com a maior que não passa de 9.

A marca não diz até onde o leitor lê. Isso quem diz é o cabeçalho: com 9 quadros confirmados, ele procura as páginas nos quadros 1 a 9, qualquer que seja a marca, e vê todo commit que já tinha terminado. A marca é um recado para o checkpoint, que não pode copiar além dela. Um leitor com o snapshot em 9 e a marca em 7 lê os nove quadros, e o que ele custa é o checkpoint parar no 7 em vez do 9: dois quadros esperam no log até ele sair. Para conferir, seis processos `sqlite3` abriram uma leitura cada, um depois de cada commit. Os quatro primeiros prenderam as marcas em 3, 4, 5 e 6. O quinto e o sexto chegaram com o log em 7 e em 8, ficaram com a marca 6, e contaram cinco e seis linhas, todas as confirmadas.

A marca 0 é especial: quer dizer que o leitor não precisa de nada do log, porque o checkpoint copiou tudo.

## O que o checkpoint espera

O checkpoint olha as marcas 1 a 4. Para cada uma, tenta a trava dela exclusiva. Se consegue, ninguém lê com a marca, e ele pode deixá-la de lado. Se não consegue, alguém lê, e o checkpoint não copia além daquela marca. É o `checkpointLimit` da parte 4, feito de travas.

```figure read-marks
Cinco marcas para todos os leitores: divide-se a que serve, sobe-se a que ninguém segura, e o checkpoint para na menor presa.
```

Para gravar no arquivo do banco ele também pega a trava da marca 0 exclusiva, porque um leitor com a marca 0 lê só o arquivo do banco. Aí ele copia, faz o sync, e grava o novo backfill no byte 96.

O log recomeça no escritor, e não no checkpoint. Quando tudo foi copiado e o escritor consegue travar as marcas 1 a 4 exclusivas (ninguém lê o log), o próximo commit dele grava o quadro 1 de novo, com sais novos, e os quadros velhos deixam de valer: os sais deles não são os do cabeçalho.

## Nove bytes de trava

| byte | nome | quem segura |
|---|---|---|
| 120 | WRITE | o escritor, exclusiva |
| 121 | CKPT | o checkpoint, exclusiva |
| 122 | RECOVER | exclusiva enquanto o índice é refeito a partir do `-wal` |
| 123-127 | READ 0-4 | os leitores de cada marca, compartilhada; exclusiva por um instante para mover uma |
| 128 | DMS | todo processo com o banco aberto, compartilhada |

A última é o **interruptor do homem morto** (*dead man's switch*). Um processo que abre o banco a tenta exclusiva. Se consegue, ninguém mais tem o banco aberto, e o `-shm` pode ser sobra de uma queda: ele o trunca, e o próximo leitor refaz o índice a partir do `-wal`. Depois segura o byte compartilhado enquanto ficar aberto.

Nesses nove bytes importa a trava, e não o conteúdo. O formato até guarda um número nos bytes 128 a 131, o quadro até onde o último checkpoint tentou copiar, e a trava do byte 128 convive com ele.

O arquivo do banco tem travas próprias. Toda conexão segura uma trava compartilhada num intervalo dele, a partir do byte 1.073.741.826, muito depois de qualquer dado. O último processo a fechar o banco tenta uma trava exclusiva ali; se consegue, faz o checkpoint e apaga o `-wal` e o `-shm`. O laboratório segura a trava compartilhada enquanto a tela estiver aberta, e assim o `sqlite3` nunca tira os arquivos debaixo dele.

## Ocupado, entre processos

Toda trava aqui é tentada, nunca esperada. Um segundo escritor não consegue travar o byte 120 e ouve `database is locked`. Um escritor com snapshot velho consegue a trava WRITE, vê que o cabeçalho mudou desde que começou a ler, solta, e ouve o mesmo erro. Um busy timeout no SQLite é um laço em volta da primeira dessas tentativas, com uma pausa curta entre uma e outra; o snapshot velho é recusado na hora, com ou sem ele. O laboratório não põe espera em nenhum dos lados, então cada tentativa responde na hora e a tela mostra cada recusa quando ela acontece.

## E sem o WAL?

No modo padrão do SQLite não existe `-shm`. As conexões se combinam só por travas no arquivo do banco, e cada uma passa por até cinco estados:

| estado | o que a conexão faz | quem mais pode estar no arquivo |
|---|---|---|
| UNLOCKED | nada | qualquer um |
| SHARED | lê | outros leitores e quem prepara uma escrita |
| RESERVED | prepara uma escrita, na memória | leitores, inclusive novos |
| PENDING | espera os leitores saírem | só os leitores que já estavam |
| EXCLUSIVE | grava no arquivo do banco | ninguém |

Um `UPDATE` pega RESERVED, e os leitores seguem. O `COMMIT` precisa gravar por cima das páginas que eles estão lendo, e por isso pede EXCLUSIVE. Enquanto houver um leitor, ele responde `database is locked` e fica em PENDING, que não deixa entrar leitor novo. Sem esse estado, um leitor entraria a cada um que sai, e o escritor esperaria para sempre.

```figure lock-ladder
Três conexões no modo journal: B prepara a escrita enquanto A lê, o `COMMIT` espera A sair, e C, que chega depois, fica de fora.
```

É essa a diferença entre os dois modos. O journal confirma gravando no lugar, onde há gente lendo, e leitores e escritor se excluem. O WAL confirma no fim do log, onde ninguém lê ainda, e os dois seguem ao mesmo tempo.

## O outro processo é o sqlite3

A tela Dois processos abre um arquivo de banco duas vezes. Um processo é o app, rodando o motor deste curso com o `-shm` mapeado do arquivo de verdade e travas POSIX nos bytes dele. O outro é o `/usr/bin/sqlite3`, o do macOS. Eles não combinam nada antes além do formato do SQLite: o motor lê quadros que o `sqlite3` gravou, o `sqlite3` lê quadros que o motor gravou, o checkpoint de um para na marca do outro, e o `PRAGMA integrity_check` diz `ok` no fim de cada roteiro.

Depois de um `ALTER TABLE` feito por este banco, o primeiro `SELECT *` do `sqlite3` ainda sai com as colunas antigas, e o segundo já traz a nova. É assim também entre dois `sqlite3`: ele prepara o comando com o esquema que tem na memória, e só ao rodá-lo vê que a versão do esquema mudou e lê o esquema de novo.

As suas peças deste checkpoint podem entrar. Com Minhas peças ligado, o motor acha páginas, grava o cabeçalho e pega marcas de leitura com o seu código, contra um SQLite de verdade do outro lado.

## O que ainda fica de fora

O laboratório nunca espera: nada de busy timeout, nada de travas que bloqueiam. O SQLite no macOS também sabe esperar uma trava no kernel, o que este curso não usa. A recuperação do índice roda, mas só o motor do próprio laboratório a começa. Os checkpoints são só do tipo passivo; `FULL`, `RESTART` e `TRUNCATE` esperam leitores, e o curso não tem espera. Um log com mais de 4.062 quadros funciona nas peças e nos testes, mas os roteiros do laboratório ficam no bloco 0.
