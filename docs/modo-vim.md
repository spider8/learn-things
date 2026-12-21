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

## Como é conferido

`VimEngineTests` compara o motor com o Vim deste Mac em 1.429 casos (`VimCases.json`) e com os 1.943
do curso Editor de texto (`Resources/editor/js/vimcases.ts`). `tools/vim/cases.py` gera os casos, e
também sorteia outros: `VIM_CASES=sorteio.json swift test --filter Vim`.

Dez comandos dos casos do curso ainda divergem do Vim, por defeito que veio do Rede Lab. Estão na
lista `differences` do teste:

- `d2ip`, `d2ap`, `d2aw`, `d2i(`: sem um segundo objeto, o Vim não faz nada, e o motor apaga o primeiro;
- `2ge` e `chX`;
- o lugar do cursor depois de `cjX` e `u`, e de `dd`, `u` e `⌃r`;
- `xjxu` e `xjxuu`: um `x` que não apaga nada não conta para o `u`.

As outras sete da lista são o recuo automático do editor, que é de propósito.
