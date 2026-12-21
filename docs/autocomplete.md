# Autocomplete no editor de TypeScript

Proposta de 21 de dezembro de 2026, ainda não aprovada.

Digitar `s.` num exercício de Parsers não mostra os métodos do `Scanner`. Não é um defeito que
apareceu: o editor dos cursos (`LearnUI/CodeEditor.swift`) nunca teve autocomplete, em curso
nenhum. Os tipos já existem, em `Resources/parsers/<idioma>/scanner.d.ts`, com a documentação de
cada método nos dois idiomas, mas nada os liga ao editor.

## O que muda

- Digitar `.` depois de uma variável de tipo conhecido abre uma lista junto ao cursor. Cada linha
  tem o nome e a assinatura (`match(p: Pattern): string | null`); embaixo, a primeira frase da
  documentação do método selecionado.
- Continuar digitando filtra. ↑ ↓ escolhem, Tab ou ↩ aceitam, Esc fecha. ⌃Espaço abre a lista
  sem digitar o ponto.
- Aceitar um método põe os parênteses, com o cursor dentro quando há parâmetro. É um passo só do ⌘Z.
- Nada aparece dentro de comentário, texto entre aspas ou RegExp, nem quando o tipo não é
  conhecido: uma lista errada ensina errado.
- No modo vim a lista só existe no modo Inserir. O primeiro Esc fecha a lista e o segundo sai do modo.

## Como o tipo é descoberto

Pelo texto, sem compilar: a anotação (`let s: Scanner`, `function f(t: Token)`), o
`new Scanner(…)` e o retorno de um método conhecido (`ts.peek().` é um `Token`). Os 25 exercícios
de Parsers já declaram `s: Scanner` ou `ts: TokenStream` no código inicial, então o caso relatado
fica coberto em todos.

`string`, `RegExp`, `Array`, `Map`, `Set`, `Math`, `Number` e `JSON` ganham uma lista escrita à
mão com os métodos mais usados.

## Onde fica

| Parte | Lugar |
|---|---|
| Lê as declarações e responde "o que cabe aqui" | `LearnCore`, sem interface, testado por texto e posição |
| A lista na tela e as teclas | `LearnUI`, no `EditorTextView` |
| As declarações de cada curso | o `EditorLanguage` do curso |

## Decisões em aberto

1. **Motor.** Recomendo o leitor próprio descrito acima. A alternativa é embutir o compilador da
   Microsoft, que acerta qualquer tipo, mas soma uns 8 MB ao app (o `sucrase` de hoje tem 200 KB)
   e pode demorar a responder a cada tecla. O leitor próprio não entende tipos inferidos mais
   longos, como o de `const x = a.map(f)[0]`; nesses casos não mostra nada.
2. **Cursos.** Recomendo os cinco que usam TypeScript: Parsers primeiro, depois Banco de dados,
   Editor, Navegador e Projeção 3D, com os tipos do `kernel.ts` de cada um. Rust, Go, Shell e SQL
   ficam de fora.
3. **Quando abre.** Recomendo só no ponto e no ⌃Espaço. Abrir a cada letra atrapalha quem está
   aprendendo a escrever a gramática.

## Fases

1. O leitor de declarações e de tipos, com testes; a lista na tela; Parsers inteiro.
2. Os outros quatro cursos, e um parágrafo na página da Biblioteca do Scanner.

Cada fase fecha com a suíte, e com a digitação de verdade na VM: `s.`, filtro, Tab, Esc, ⌘Z, com
e sem o modo vim, claro e escuro, em inglês e português.
