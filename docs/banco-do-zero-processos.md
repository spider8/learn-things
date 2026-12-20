# Banco do zero: dois processos no mesmo arquivo

A parte 4 deixou as conexões num programa só, dividindo um objeto `Wal`. Este documento leva o
banco para onde o SQLite de verdade vive: processos separados que dividem só os arquivos. É o
checkpoint 19, a primeira peça da parte 5 (*Mais perto do SQLite*), e a tela Dois processos do
laboratório. O spec geral do curso é o [banco-do-zero.md](banco-do-zero.md).

Fontes: [walformat.html](https://www.sqlite.org/walformat.html) (o formato do `-shm`),
[wal.html](https://www.sqlite.org/wal.html), [fileformat2.html §4](https://www.sqlite.org/fileformat2.html#the_write_ahead_log)
e o `wal.c` do SQLite para a ordem das operações. Tudo foi conferido contra o `/usr/bin/sqlite3`
3.54 do macOS, lendo o `-shm` e as travas que ele deixa.

## O que entra

**O `-shm` no formato do SQLite.** Little-endian (a ordem da máquina), em blocos de 32.768 bytes:

- bytes 0–47 e 48–95: o `WalIndexHdr` duas vezes (versão 3007000, contador de mudanças, gravado,
  big-endian, tamanho da página, quadros, páginas, a soma do último quadro, os sais copiados do
  `-wal` como bytes, e a soma dos bytes 0–39). O escritor grava a cópia 2 e depois a 1; o leitor
  só aceita cópias iguais com a soma certa.
- bytes 96–135: `WalCkptInfo` (backfill, as cinco marcas, os bytes de trava, backfill tentado).
- a lista de páginas de cada quadro (bloco 0 a partir do byte 136, com 4.062 quadros; os outros com
  4.096) e a tabela de hash de 8.192 vagas de 2 bytes no byte 16.384, hash `(página × 383) & 8191`,
  sondagem linear, valor = posição no bloco a partir de 1.

**As travas.** Travas POSIX (`fcntl`, `F_SETLK`, nunca `F_SETLKW`) nos bytes do `-shm`: WRITE 120,
CKPT 121, RECOVER 122, READ 0–4 em 123–127, DMS 128. No arquivo do banco, a trava SHARED no
intervalo a partir de 0x40000002 (pela dança do byte PENDING), que impede o último a fechar de
apagar o `-wal` e o `-shm` debaixo do outro.

**O protocolo**, na ordem do `wal.c`:

- `walTryBeginRead`: marca 0 quando o backfill alcança o log; senão a maior marca ≤ quadros, subir
  uma marca livre com a trava exclusiva dela, a trava compartilhada, e conferir de novo marca e
  cabeçalho.
- `walBeginWriteTransaction`: WRITE exclusiva e o cabeçalho igual ao do snapshot, senão ocupado
  (o `SQLITE_BUSY_SNAPSHOT`).
- `walRestartLog`: o escritor que leu com a marca 0, com o backfill > 0 e as marcas 1–4 livres,
  recomeça o log com sais novos (`salt1 + 1`, `salt2` novo) e zera as marcas.
- `walCheckpoint` passivo: o limite é a menor marca seguida por alguém (trava exclusiva falha), a
  marca 0 exclusiva para gravar no banco, o sync, o backfill.
- `walIndexRecover`: com WRITE, CKPT e RECOVER exclusivas, refaz o índice a partir do `-wal`.
- A dança do DMS: o primeiro a abrir zera o `-shm`.

## Decisões

1. **A peça do aluno é o índice compartilhado, não o protocolo inteiro.** As cinco peças
   (`shmAppend`, `shmFind`, `shmWriteHeader`, `shmReadHeader`, `shmBeginRead`) são o que muda de
   verdade em relação à parte 4: o formato do `-shm` e a marca de leitura. O escritor, o
   checkpoint, o recomeço do log e a recuperação ficam prontos em `processes.ts` e são explicados
   na leitura. Cinco peças é o tamanho dos outros checkpoints.
2. **O outro processo é sempre o `/usr/bin/sqlite3`.** Travas POSIX são do processo: duas conexões
   no mesmo processo nunca se bloqueiam, e fechar qualquer descritor solta todas. Abrir o mesmo
   arquivo com `import SQLite3` dentro do app quebraria as duas coisas. O `sqlite3` roda como
   subprocesso com `stdin` e `stdout` em pipes, e cada comando termina com `.print` de um marcador,
   que dá a ordem sem medir tempo.
3. **O `-shm` é memória compartilhada de verdade.** O `SharedFiles` mapeia cada bloco com `mmap` e o
   entrega ao JavaScript como `Uint8Array` sem cópia. O byte que o `sqlite3` grava é o byte que a
   peça lê.
4. **Nada espera.** Os dois lados rodam sem busy timeout (`.timeout 0` no `sqlite3`, `F_SETLK` no
   app). Toda recusa é um erro na hora, e os testes nunca dependem de relógio.
5. **O banco do laboratório nasce do nosso motor.** O `sqlite3` da Apple cria arquivos com 12 bytes
   reservados por página; o motor do curso não lida com isso. O roteiro monta o banco na memória
   com o nosso motor, grava o arquivo e só então abre os dois processos.
6. **Voltar um passo é recomeçar.** Uma rodada é uma pasta temporária nova; voltar repete os passos
   anteriores do zero. Os mesmos passos dão sempre as mesmas saídas, travas, marcas e quadros: os
   sais do motor vêm de uma semente fixa, e os sais aleatórios que o `sqlite3` põe no `-wal` não
   mudam nada que a tela ou os testes comparam.
7. **`Database` ganhou ganchos, não uma cópia.** `begin`, `writeLock`, `commit`, `rollback` e
   `pragma` passaram de `private` a `protected` em `commands.ts`, e o `ProcessDatabase` os
   sobrescreve. A execução de SQL continua num lugar só.
8. **A pasta da parte 5 é `closer`** (`Resources/database/<idioma>/closer`), com
   `DatabasePart.closer`. A solução da parte vem de `DatabaseSources.solutions(_:)`, que recorta do
   primeiro marcador de checkpoint: outra peça da parte 5 que more em outro arquivo só acrescenta
   o arquivo dela ali.

## Perguntas em aberto, com a recomendação seguida

- **O aluno escreve também o checkpoint entre processos?** Recomendação: não neste checkpoint. A
  conta do limite é a mesma do `checkpointLimit` da parte 4, só que feita de travas; a leitura a
  descreve e a tela mostra o checkpoint parando na marca. Se a parte 5 crescer, é o candidato a
  checkpoint seguinte.
- **Mostrar busy timeout?** Recomendação: não. Esperar mede tempo, e a tela e os testes ficariam
  sujeitos a relógio. A leitura diz que o busy timeout é um laço em volta das mesmas tentativas.
- **Um terceiro processo (dois `sqlite3`)?** Recomendação: não. O que o aluno escreve roda num dos
  lados; dois `sqlite3` entre si não mostram a peça dele.
- **`-shm` com mais de um bloco no laboratório?** Recomendação: só nos testes da peça
  (`Frame 4063 starts block 1`, `shmFind looks in the newer block first`). Um roteiro com 4.063
  quadros não se lê numa tela.
- **Checkpoints `FULL`, `RESTART`, `TRUNCATE`?** Recomendação: só o passivo. Os outros esperam
  leitores.

## A tela Dois processos

Rota `processes` (`-route database/processes`), na seção Laboratório da barra lateral. Três
roteiros (`-scenario readers|writers|restart`, `-step <n>` para abrir com n passos já rodados):

- **Um leitor que não espera**: este banco lê com uma transação aberta enquanto o `sqlite3` grava;
  o checkpoint do `sqlite3` para na marca dele (`0|2|1`) e vai até o fim depois do `COMMIT`.
- **Um escritor por vez**: a trava WRITE recusa o `sqlite3` enquanto este banco escreve, e este
  banco enquanto o `sqlite3` está num `BEGIN IMMEDIATE`.
- **O log recomeça**: um escritor com snapshot velho é recusado; depois de um checkpoint completo,
  este banco recomeça o `-wal` com sais novos e o `sqlite3` lê os quadros dele.

Cada roteiro termina com `PRAGMA integrity_check` no `sqlite3`. À esquerda, os passos com o que
cada um imprimiu e uma nota; embaixo, um comando livre em qualquer dos processos. À direita, as
nove travas com quem segura cada uma, as duas cópias do cabeçalho, o backfill e as marcas, e os
quadros do `-wal`. O seletor Minhas peças troca as peças do aluno no motor, como nas outras telas.

## Como é conferido

- `node tools/database/check.mjs closer/shm` (e `--lang pt`): a solução passa nos 16 testes e o
  código inicial falha em todos por expectativa.
- `node tools/database/wrong.mjs`: 20 respostas erradas do checkpoint 19, todas pegas nos dois
  idiomas.
- `Tests/DatabaseCoreTests/ProcessTests.swift`, contra o `sqlite3` de verdade: cada roteiro imprime
  o que diz nos dois idiomas, com o cabeçalho do `-shm` válido depois de cada passo; a marca de
  leitura segura o checkpoint; a trava WRITE é vista pelo outro lado; o log recomeça com sais novos;
  os roteiros rodam iguais com as soluções como peças do aluno; e o código inicial não corrompe o
  arquivo.

## O que fica de fora

Espera por trava (busy timeout, `F_SETLKW`, o `SQLITE_ENABLE_SETLK_TIMEOUT` da Apple), checkpoints
que esperam, o modo de travamento exclusivo (`locking_mode=EXCLUSIVE`, sem `-shm`), o `-shm` em
máquina big-endian e a recuperação começada pelo `sqlite3` (só o motor do laboratório a começa).
