# Modo vim nos editores de código

Portado do Rede Lab (`~/Learn/rede-lab`) em 21 de dezembro de 2026, com o mesmo comportamento de lá.
Vale para todo `CodeEditor` editável. As anotações, a entrada padrão do Rascunho e os campos de texto
do HTTP ficam de fora.

## Decisões

- **Nada além do que o Rede Lab tem.** Sem `gc`, `sa`/`sd`/`sr` nem `:w`. As sete leituras sobre o Vim
  continuam lá; aqui há uma folha de comandos, em Ajuda ▸ Comandos do modo vim.
- **Desligado por padrão**, em `SettingsKey.vimMode` (⌥⌘V). A numeração relativa
  (`SettingsKey.relativeLineNumbers`) vem ligada e só vale com ele.
- **O `y` copia também para o Mac; `d`, `c` e `x`, não.** O `p` usa o registro do motor, um só para
  todos os editores (`VimRegister.shared`), e `"+p` cola do Mac.
- **Vários editores numa página** (`sharesPage`, os cartões do SQL): a altura da faixa é reservada em
  todos, para a página não pular, e o texto, o cursor e a numeração
  relativa só aparecem no que tem o foco.

## Onde está

| Arquivo | O que faz |
|---|---|
| `LearnCore/Vim/VimEngine.swift` | modos, gramática dos comandos, repetir e desfazer |
| `LearnCore/Vim/VimBuffer.swift` | movimentos e objetos de texto |
| `LearnCore/Vim/VimText.swift` | o protocolo que o motor usa para ler e mudar o texto |
| `LearnUI/VimController.swift` | teclas do AppKit, área de transferência, desfazer, cursor em bloco |
| `LearnUI/VimStatusBar.swift` | a faixa do modo |
| `LearnThings/VimHelpSheet.swift` | a folha de comandos |

O motor não importa o AppKit, e os testes dele usam um texto de mentira.

## O que o motor segue do Vim, e o que não tem

- A quebra de linha no fim do arquivo não é uma linha: o texto que abre com ela (`endsInBreak`) a mantém,
  e `G`, `dd`, `yyGp` e `}` param na última linha escrita.
- `R` e os operadores `=`, `gu`, `gU`, `g~`, `gq`, `gw` e `g?` não existem. O motor lê o comando inteiro (o
  texto do `R` até o Esc, o movimento do operador), não muda nada e avisa na faixa: sem isso, o resto da
  sequência virava comando. Numa seleção, `gu`, `gU` e `g~` valem como `u`, `U` e `~`.
- Na numeração relativa, as linhas com marca de erro mantêm o número real, que é o que a mensagem diz.

## O que o editor faz por fora do motor

No modo Inserir quem digita é a `NSTextView`, e o motor descobre o que foi digitado comparando o texto.
Isso só vale enquanto o cursor não sai do lugar, então:

- cursor que anda sem o texto mudar (setas, clique) chama `resumeInsertion`: começa outra inserção;
- o que move o cursor e ainda é digitação (o Enter entre `{}`, o autocomplete) vai dentro de `typing { }`;
- o que muda o texto sem ser digitado (⌘/, recuo de linhas) passa por `editWithoutTyping`;
- a troca do texto inteiro (Restaurar, exemplos) chama antes `leaveInsert`.

## Como é conferido

`VimEngineTests` compara o motor com o Vim deste Mac em 2.457 casos (`VimCases.json`) e com os 2.247
do curso Editor de texto (`Resources/editor/js/vimcases.ts`). `tools/vim/cases.py` gera os casos, e
também sorteia outros: `VIM_CASES=sorteio.json swift test --filter Vim`.

Onze comandos dos casos do curso ainda divergem do Vim, quase todos em volta do `u`. Estão na lista
`differences` do teste:

- o lugar do cursor depois de `cjX` e `u`, e de `dd`, `u` e `⌃r`;
- `xjxu`, `xjxuu` e `xxuu⌃r⌃ru`: um `x` que não apaga nada não conta para o `u`;
- `xcwX<Esc>.uu`, `xiX<BS><Esc>u` e `xch<Esc>u`: uma mudança que deixa o texto igual não empilha nada, e no
  Vim o `u` a gasta;
- `jdi"k`, `ci"X<Esc>jw.` e `d3wG5.gg.`: o objeto que falha mantém a coluna desejada, um `X` que não apagou
  nada não vira a mudança do `.`, e a contagem dada a um `.` não vale para o seguinte.

As outras sete da lista são o recuo automático do editor, que é de propósito. Nos sorteios aparece mais uma
diferença, também de propósito: copiar um trecho vazio (`yh` no começo da linha) não apaga o que já estava
copiado, porque o registro é a área de transferência do Mac.
