# Autocomplete in the TypeScript editor

Proposed on December 21, 2026, approved and done the same day, with the recommendations below.

Typing `s.` in a Parsers exercise didn't show the `Scanner` methods. The web playground the course
came from suggested the methods (with Monaco); the native editor (`LearnUI/CodeEditor.swift`) never
had that, and the extraction removed from the text the sentence that promised it. The types already exist, in `Resources/parsers/<language>/scanner.d.ts`, with the documentation of
each method in both languages, but nothing connects them to the editor.

## What changes

- Typing `.` after a variable of a known type opens a list next to the cursor. Each row
  has the name and the signature (`match(p: Pattern): string | null`); below, the
  documentation of the selected method.
- Typing on filters. ↑ ↓ choose, Tab or ↩ accept, Esc closes. ⌃Space opens the list
  without typing the dot; ⌥Esc and F5, the macOS completion shortcuts, do the same, because ⌃Space
  may be taken by keyboard switching.
- Accepting a method adds the parentheses, with the cursor inside when there is a parameter. It is a single ⌘Z step.
- Nothing appears inside a comment, quoted text or RegExp, or when the type is not
  known: a wrong list teaches the wrong thing.
- In vim mode the list only exists in Insert mode. The first Esc closes the list and the second leaves the mode.

## How the type is found

From the text, without compiling: the annotation (`let s: Scanner`, `function f(t: Token)`), the
`new Scanner(…)` and the return of a known method (`ts.peek().` is a `Token`). All 32 Parsers
exercises already declare `s: Scanner` or `ts: TokenStream` in the starter code, so the reported case
is covered in all of them.

`string`, `RegExp`, `Array`, `Map`, `Set`, `Math`, `Number`, `JSON` and others have their declarations
written by hand in `Resources/shared/ts/builtins.<language>.d.ts`.

The measure is the solutions: `CompletionCoverageTests` deletes what comes after each dot in the solutions
of the six courses and checks whether the name is in the list. It is at more than 99% of the dots; the rest is `any` or
a free key of a `Record`.

## Where it lives

| Part | Place |
|---|---|
| Reads the declarations and answers "what fits here" | `LearnCore/TypeScript`, no interface, tested by text and position |
| The list on screen and the keys | `LearnUI/CompletionController.swift` and `CompletionPanel.swift` |
| Each course's declarations | the course's `EditorLanguage` |

## Open decisions

1. **Engine.** I recommend our own reader described above. The alternative is to embed Microsoft's
   compiler, which gets any type right, but adds about 8 MB to the app (today's `sucrase` is 200 KB)
   and may take a while to respond to each keystroke. Our own reader doesn't understand longer inferred
   types, like that of `const x = a.map(f)[0]`; in those cases it shows nothing.
2. **Courses.** I recommend the six that use TypeScript: Parsers first, then TCP, Database,
   Editor, Browser and 3D Projection, with the types from each one's `kernel.ts`. Rust, Go, Shell and SQL
   stay out.
3. **When it opens.** I recommend only on the dot and on ⌃Space. Opening on every letter gets in the way of
   someone who is learning to write the grammar.

## Phases

1. The declaration and type reader, with tests; the list on screen; all of Parsers.
2. The other five courses, and a paragraph on the Scanner Library page.

Each phase closes with the suite, and with real typing in the VM: `s.`, filter, Tab, Esc, ⌘Z, with
and without vim mode, light and dark, in English and Portuguese.
