# Gotchas do curso de editor de texto

O que custou tempo no curso "Editor de texto" (um editor como o Vim, do zero) e a regra que evita
repetir. Leia também o `gotchas.md` da raiz, que vale para todos os cursos.

## Conteúdo

- **O conteúdo se escreve em `tools/editor/content`, não em `Resources`.** Cada checkpoint tem
  `meta.json`, `en.md`, `pt.md`, `starter.ts` e `tests.ts` com os dois idiomas lado a lado
  (`T('en', 'pt')` e linhas `// en:` / `// pt:`); `tools/editor/split.mjs` gera os arquivos de
  `Resources/editor/<idioma>`. Editar o gerado se perde na rodada seguinte; `split.mjs --check`
  diz se os dois estão de acordo.
- **Comentário em bloco com `en:` e `pt:` dentro passa inteiro para os dois idiomas.** O
  `split.mjs` só separa linhas `// en:` e `// pt:`; o teste "English content has no Portuguese"
  pegou três `/* en: ... pt: ... */`.
- **Rode `node tools/editor/check.mjs`, `wrong.mjs` e `challenge.mjs` antes do `swift test`.**
  Levam menos de um segundo e cinco segundos; o `check` confere solução, código inicial e a forma
  de cada falha, e o `wrong` as 66 respostas erradas, nos dois idiomas.
- **Teste de desempenho por tempo não pega uma busca linear.** No V8, o `rowOf` linear em 20 mil
  linhas cabia em 100 ms. O teste conta as leituras de `starts` com um `Proxy`: no máximo 40 por
  chamada.
- **Toda afirmação sobre o Vim se confere no Vim deste Mac**, com `vim -u NONE -i NONE -N -es`.
  Um teste que esperava `2fu` na coluna 8 estava errado: no Vim ele falha. `d}` não existe no
  curso, e saiu de três textos.

## Figuras

- **A figura é escolhida pela forma da foto, não pelo `view` do checkpoint.** Uma falha do
  `checkVim` mostra a tela (`{ lines, cursor, mode }`) até num checkpoint do gap buffer. O `view`
  diz só o que os testes desenham quando passam, e o teste "pictures have a shape" cobra que ele
  seja verdade: quem só tem a tela numa falha (keys, cursor, textobjects, repeat) fica sem `view`.

## Editor de bolso

- **O `WKWebView` usa um armazenamento não persistente e só navega para o HTML que o app monta**
  (`navigationType == .other`). O texto vai para o progresso pelo `__page.content()`, não por
  `localStorage`.
- **Comando para a página antes do `didFinish` se perde em silêncio.** O `evaluateJavaScript`
  numa página que ainda carrega não dá erro nenhum. O `PocketLab` guarda o que manda numa fila
  até o `pageLoaded()`; é assim que `-scenario challenge` funciona na abertura.
- **Ler um arquivo não é do laboratório.** O `TextFile.read` mora no `EditorCore`, fora do
  `@MainActor`, e os testes o chamam sem a interface.
- **Um arquivo do aluno que não carrega não derruba a página:** o `EditorEngine` roda cada arquivo
  num `JSContext` com prazo antes, e um que lança exceção ou não termina fica de fora, com aviso.
