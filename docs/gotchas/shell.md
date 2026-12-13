# Armadilhas do Learn Shell

O que já custou tempo neste repositório. Leia antes de mexer no corretor, nos exemplos ou no
conteúdo.

## O bash e as ferramentas

- **É o `/bin/bash` 3.2 do macOS, e as ferramentas são BSD.** Nada de `declare -A`, `mapfile`,
  `${var,,}`, `grep -P`, `\d`, `sed -i` sem argumento, `sort -h` com GNU em mente. Quando algo
  muda no bash 4+ ou no GNU, o texto avisa em uma frase, e o exemplo roda no que o Mac tem.
- **No shell do agente, `grep` pode ser um alias para o ugrep.** Ao experimentar um comando para
  o curso, use `/usr/bin/grep`; senão a saída e as mensagens não batem com as do app.
- **O `printf` do bash 3.2 conta bytes na largura.** `%-10s` com `preço` sai uma coluna mais
  curta, porque `ç` ocupa dois bytes. O capítulo 1 avisa; nos exercícios, cabeçalhos de tabela
  ficam sem acento.
- **Ambiente montado do zero.** `PATH=/usr/bin:/bin:/usr/sbin:/sbin`, `LANG=en_US.UTF-8`,
  `TERM=dumb`, e `HOME` = a pasta da rodada. Nada do Homebrew no `PATH`: um exemplo que
  funciona no Terminal pode não funcionar no app.
- **O `tr` BSD entende acentos em UTF-8** com esse `LANG`, então contar palavras do poema
  funciona; com `LANG=C` não funcionaria.

## Corretor e exemplos

- **O script fica na raiz da pasta da rodada**, junto dos arquivos de dados. `ls` e `*` veem o
  próprio script (`exemplo.sh`, `example.sh` ou o arquivo do exercício). Exemplos e exercícios
  de glob criam uma subpasta com linhas escondidas (`#| `) ou com `files` do teste.
- **Exemplos recebem todos os arquivos de dados do idioma; exercícios, só os do `data`.**
- **Um exemplo `bash` passa só com código 0 e saída de erro vazia.** Os que escrevem na saída de
  erro de propósito são `bash,erro:trecho`; os que terminam com outro código, `bash,falha`.
- **`bash -n` antes de rodar.** Erro de sintaxe vira diagnóstico com linha, e o script não roda.
  O bash repete a linha do código depois da mensagem (`` `código' ``); o parser joga essa
  linha fora.
- **Processos no próprio grupo.** O `ProcessRunner` usa `posix_spawn` com `SETPGROUP` e mata o
  grupo inteiro no prazo, no limite de saída e ao terminar: um `sleep 100 &` do aluno não fica
  vivo. `posix_spawn_file_actions_addchdir_np` é obsoleto no macOS 26; use o sem `_np`.
- **Etapas do pipeline** saem do último comando de nível de topo do bloco. O teste confere que
  a última etapa dá a mesma saída que o bloco inteiro; o botão só aparece quando as etapas do
  código que roda batem com as do que aparece.

## Dois idiomas

- **O curso existe duas vezes, com os mesmos ids** (`Resources/en` e `Resources/pt`). Um
  capítulo, bloco, marca, título, teste, dica ou opção a mais num só dos lados quebra o
  `LanguageTests`. Mudou um, mude o outro no mesmo commit.
- **Os dados de exemplo mudam de nome e de conteúdo** (`vendas.csv`/`sales.csv`,
  `poema.txt`/`poem.txt`). A paridade só conta quantos são; quem mexe num precisa refazer as
  contas que o texto cita no outro.
- **O arquivo do aluno tem nome inglês no curso em inglês** (`"file"` no `exercise.json`), e os
  exemplos rodam como `example.sh`: é o nome que aparece nas mensagens do bash.
- **As respostas erradas ficam em `Tests/ShellCoreTests/WrongAnswers/<idioma>/<id>/`, com os
  mesmos nomes de arquivo nos dois lados.**
- **Trocar de idioma troca o arquivo de progresso** (`progresso.json`, `progress-en.json`).
