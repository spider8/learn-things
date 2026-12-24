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

## Um cabeçalho que ninguém trava

Toda transação começa lendo o cabeçalho, para saber até onde vai o log. Se isso pedisse uma trava, cada leitor esperaria os outros. Então ninguém o trava. O escritor grava a cópia 2 primeiro, depois a cópia 1. O leitor lê a cópia 1, depois a cópia 2, e só as aceita se forem iguais e a soma dos primeiros 40 bytes estiver certa. Um leitor que pegou o escritor no meio vê duas cópias diferentes, e lê de novo.

Os sais do cabeçalho são copiados byte a byte do cabeçalho do `-wal`, e por isso continuam big-endian num arquivo little-endian. É o único lugar onde as duas ordens de bytes se encontram, e um teste desta parte passa os 96 bytes de um `-shm` de verdade do `sqlite3` pelo seu `shmReadHeader`.

## As marcas dos leitores

Um snapshot na parte 4 era um número, o quadro onde o log terminava quando ele começou. Entre processos esse número precisa ficar num lugar que o checkpoint enxergue, e o checkpoint precisa saber se alguém ainda o usa. Isso é uma **marca de leitura**: um de cinco números no `-shm`, cada um com o próprio byte de trava. Um leitor segura a trava da sua marca compartilhada até terminar.

São só cinco, então os leitores as dividem. Um leitor que precisa do quadro 9 pega uma marca que já diz 9, se houver; senão, sobe até 9 uma marca que ninguém segura, o que pede a trava dela exclusiva por um instante; e quando todas estão seguras em outros valores, ele se contenta com a maior que não passa de 9. Aí ele lê menos do log do que poderia. Isso nunca está errado, porque o checkpoint não copiou além da marca dele, e os quadros depois dela são mais novos do que o que ele prometeu ver.

A marca 0 é especial: quer dizer que o leitor não precisa de nada do log, porque o checkpoint copiou tudo.

## O que o checkpoint espera

O checkpoint olha as marcas 1 a 4. Para cada uma, tenta a trava dela exclusiva. Se consegue, ninguém lê com a marca, e ele pode deixá-la de lado. Se não consegue, alguém lê, e o checkpoint não copia além daquela marca. É o `checkpointLimit` da parte 4, feito de travas.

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

O arquivo do banco tem travas próprias. Toda conexão segura uma trava compartilhada num intervalo dele, a partir do byte 1.073.741.826, muito depois de qualquer dado. O último processo a fechar o banco tenta uma trava exclusiva ali; se consegue, faz o checkpoint e apaga o `-wal` e o `-shm`. O laboratório segura a trava compartilhada enquanto a tela estiver aberta, e assim o `sqlite3` nunca tira os arquivos debaixo dele.

## Ocupado, entre processos

Toda trava aqui é tentada, nunca esperada. Um segundo escritor não consegue travar o byte 120 e ouve `database is locked`. Um escritor com snapshot velho consegue a trava WRITE, vê que o cabeçalho mudou desde que começou a ler, solta, e ouve o mesmo erro. Um busy timeout no SQLite é um laço em volta dessas tentativas, com uma pausa curta entre elas. O laboratório não põe espera em nenhum dos lados, então cada tentativa responde na hora e a tela mostra cada recusa quando ela acontece.

## O outro processo é o sqlite3

A tela Dois processos abre um arquivo de banco duas vezes. Um processo é o app, rodando o motor deste curso com o `-shm` mapeado do arquivo de verdade e travas POSIX nos bytes dele. O outro é o `/usr/bin/sqlite3`, o do macOS. Eles não combinam nada antes além do formato do SQLite: o motor lê quadros que o `sqlite3` gravou, o `sqlite3` lê quadros que o motor gravou, o checkpoint de um para na marca do outro, e o `PRAGMA integrity_check` diz `ok` no fim de cada roteiro.

Depois de um `ALTER TABLE` feito por este banco, o primeiro `SELECT *` do `sqlite3` ainda sai com as colunas antigas, e o segundo já traz a nova. É assim também entre dois `sqlite3`: ele prepara o comando com o esquema que tem na memória, e só ao rodá-lo vê que a versão do esquema mudou e lê o esquema de novo.

As suas peças deste checkpoint podem entrar. Com Minhas peças ligado, o motor acha páginas, grava o cabeçalho e pega marcas de leitura com o seu código, contra um SQLite de verdade do outro lado.

## O que ainda fica de fora

O laboratório nunca espera: nada de busy timeout, nada de travas que bloqueiam. O SQLite no macOS também sabe esperar uma trava no kernel, o que este curso não usa. A recuperação do índice roda, mas só o motor do próprio laboratório a começa. Os checkpoints são só do tipo passivo; `FULL`, `RESTART` e `TRUNCATE` esperam leitores, e o curso não tem espera. Um log com mais de 4.062 quadros funciona nas peças e nos testes, mas os roteiros do laboratório ficam no bloco 0.
