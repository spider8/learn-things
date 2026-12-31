<h1 align="center">Learn Tokenizers and Parsers</h1>

<p align="center"><em>from text to tree</em></p>

<p align="center"><strong>English</strong> · <a href="README.pt-BR.md">Português</a></p>

<p align="center">
A course on how text becomes tokens and tokens become a tree, in a native macOS app. Twenty-one chapters go from<br>
a tokenizer written by hand to recursive descent, Pratt, LR, PEG and Earley, with 47 interactive diagrams, most of them running a real parser on your input.<br>
Then you work through 40 exercises in TypeScript, from a clock time to the loop of an LR parser, and 1,538 tests grade them as you type.
</p>

<p align="center">
  <img src="https://img.shields.io/badge/macOS-26%2B-black?logo=apple" alt="macOS 26+">
  <img src="https://img.shields.io/badge/Swift-6-F05138?logo=swift&logoColor=white" alt="Swift 6">
  <img src="https://img.shields.io/badge/SwiftUI-Liquid%20Glass-0A84FF" alt="SwiftUI">
  <img src="https://img.shields.io/badge/TypeScript-JavaScriptCore-3178C6?logo=typescript&logoColor=white" alt="TypeScript on JavaScriptCore">
</p>

Part of [Learn Things](../../../README.md), ten hands-on courses in one macOS app.

![The LR and LALR chapter: the course sidebar with chapters and exercise modules, the chapter's fact card and LR driver code, and the inspector with the page outline, its two interactive figures and the exercise that goes with it](../../screenshots/parsers.png)

## What's inside

- **21 chapters** in five sidebar groups: From text to tokens (what a parser does, the lexer, the tokenizer by hand, positions and comments, strings and escapes, tokens and context), From tokens to tree (grammars, the two families), Techniques (recursive descent, table-driven LL(1), Pratt, LR and LALR, building the LR table, PEG and packrat, combinators, Earley and GLR), Build your parser (errors and recovery) and Reference (comparison, who uses what, a glossary of 54 terms, and 41 sources).
- **47 interactive diagrams** inside the chapters. Most run the technique on the guide's own engine: you pick or type an input and see what the parser does with it, step by step where there are steps.
- **40 exercises in 8 modules**, with 1,538 tests in all and 3 or 4 hints each. One module builds a tokenizer in eight steps, and the last step puts a parser on top of it. You write the code in TypeScript in the app's editor, and in the last module, the loop that runs on a ready-made automaton or table; it runs on JavaScriptCore, with no Node and no server.
- **Grammar:** `calc.gram`, a six-rule calculator grammar in EBNF that you can edit, analyzed as you type and drawn as syntax diagrams.
- **Parsing bench:** one expression parsed by recursive descent, Pratt or shift-reduce, rewound step by step.
- **Scanner library:** the reference for the `Scanner`, `TokenStream` and `ParseError` objects every exercise uses, with a lab that runs the methods on a text.
- **English and Brazilian Portuguese:** chapters, diagrams, exercises, test data, hints and grader messages exist in both.

## The guide

Each chapter is a reading column with the text, code sketches in JavaScript, tables and diagrams. Technique chapters open with a fact card (direction, grammars it accepts, time, how it's built). The inspector shows the page outline, the chapter's diagrams under **Interactive**, and under **Practice** the exercises that use the technique; **Next** at the end goes to the following chapter.

The Pratt chapter is the longest, with 45 sections: binding power, `nud` and `led`, recipes for prefix, postfix, call, ternary and assignment, errors and recovery, nine pitfalls, and seven ways to write the same expression parser, from a ladder of levels to shunting-yard, compared side by side.

![The Pratt chapter's precedence lab: an operator table with a level and an associativity for each operator, the expression 1 + 2 * 3 ^ 2 ^ 2 - 4 with the binding powers around each operator, and the resulting grouping](../../screenshots/courses/parsers/pratt-lab.png)

## Interactive diagrams

| Chapter | Diagrams |
| --- | --- |
| What a parser does | the same program in five forms; one line of code from characters to tokens to tree; the same input as a CST and as an AST |
| The lexer | the subset construction; maximal munch, with a mark on the last accepting state; how large the construction can get |
| The tokenizer by hand | the loop, with the path the first character chooses |
| Positions and comments | the table of line starts, and the search that turns a position into line and column |
| Strings and escapes | the string as written and its value; three ways to react to the same error |
| Tokens and context | the stack of modes of a string with code inside |
| Grammars | a derivation you carry out; one text, two readings; how many trees fit in one expression; whose `else` it is; where each machine loses count; a map of the grammar classes |
| Two families | who has to choose first, top-down or bottom-up |
| Recursive descent | the three functions, the call stack and the trees built as calls return; left recursion, the call that goes nowhere |
| Table-driven LL(1) | FIRST and FOLLOW, one pass at a time; the prediction table, with the cell used at each step; where the table has a conflict; the grammar without left recursion and the tree it gives |
| Pratt | three tugs of war over an operand; the precedence lab; the loop, one token at a time |
| LR and LALR | shift and reduce over a 12-state SLR(1) table the app generates; a conflict you settle, and yacc does too |
| Building the LR table | the automaton that grows from a single item; the same state in LR(0), SLR, LR(1) and LALR |
| PEG and packrat | how the order of alternatives changes the language; the repetition that gives nothing back; the memo table, one cell per question; rule calls with and without it |
| Combinators | each combinator as a box, call by call |
| Earley and GLR | the Earley sets, one item at a time; the forest of trees; GLR's graph-structured stack; the CYK table |
| Errors and recovery | three recovery strategies on the same file; panic mode, token by token; the green tree and the red one; what an edit can keep from the old tree; Python's stack of levels |
| Comparison | your situation picks the matching rows of the comparison table |
| Who uses what | a timeline from 1960 to 2024 |

The step-by-step diagrams have a player (start, previous, play, next) and a sentence explaining each step. Inputs have a length limit and every run has a time limit, so a pathological input can't freeze the window.

![The Earley sets for S → S "+" S | n on the input n + n + n, at the last step: the six sets side by side, each item with the set where it began, and the finished S begun at 0 that accepts the input](../../screenshots/courses/parsers/earley.png)

## Exercises

| Module | Exercises | Tests |
| --- | --- | --- |
| 1. First steps | Sequence, Alternatives, Repetition, Optional | 62 |
| 2. Recursion and structure | Recursion, Lists and precise errors, Left factoring | 63 |
| 3. Your tokenizer | Numbers, names and symbols, Keywords and operators, Comments, line and column, Strings with escapes, Carrying on after an error, Indentation as tokens, Code inside a string, From token to tree | 337 |
| 4. Expressions | Left recursion, Precedence, Right-associativity, Postfix chains | 135 |
| 5. Pratt in depth | The Pratt loop, Right side and prefix, nud and led in a table, Leds that are not binary, Ternary and assignment, Shunting-yard, Precedence table | 315 |
| 6. Real languages | Lexer and tokens, Full JSON, SQL SELECT, Regex parser | 256 |
| 7. Production techniques | Try and backtrack, Mini-language, Error recovery | 147 |
| 8. Tables and automata | Maximal munch, Until nothing changes, A stack instead of calls, Closure and goto, Shift and reduce, Ask only once, “Predict, scan, complete” | 135 |

![The Full JSON exercise solved: the TypeScript editor with the parser, the 85 tests passed below it, and the inspector with the task and the grammar as syntax diagrams](../../screenshots/courses/parsers/exercise.png)

- **Editor** with TypeScript highlighting, line numbers, the methods suggested after a dot, and the error line marked. **Test** (⌘↩) runs every test; with **Run on edit** on, they run again whenever the code changes.
- **Tests** shows, for each input, whether the parser should accept it (and with what value) or reject it with a `ParseError` at a given position, next to what your parser did. **Failures only** filters the list, and a failed test opens in **Try it** or jumps to its line.
- **Try it** runs your parser on any input and draws every rule call as a box under the characters it consumed, one row per level of nesting. The player replays the calls one by one, and clicking a box shows its call stack, what it returned and the line that called it.
- **Console** collects `console.log` output, grouped by test and by Try it.
- The inspector holds the task, the grammar as syntax diagrams or EBNF, what `parse` returns, the code that comes ready, the idea behind the exercise, where the technique shows up in real compilers, and the **Hints**, one at a time. **Solution** asks before showing it.
- An infinite loop times out only the test it is in, and left recursion is reported by name instead of a stack overflow.

**Explain**, next to a compile error or a failed test, asks the Mac's on-device model why it failed.

## Grammar

`calc.gram` is the grammar of the calculator the bench parses: `expr`, `term`, `unary`, `power`, `factor` and `number`. The **Analysis** below the editor reports left recursion, names used without a rule, rules no path reaches, and rules that can match nothing. As it ships, the grammar is left-recursive in `expr` and `term`, on purpose. **Syntax diagrams** draws one railroad diagram per rule, the edits are saved automatically, and **Restore original** brings the shipped grammar back. The bench always parses the calculator, whatever you write here: from this file it only takes whether the grammar is left-recursive.

![The Grammar screen: calc.gram in the editor, the analysis pointing out left recursion in expr and term, and the syntax diagrams of the six rules](../../screenshots/courses/parsers/grammar.png)

## Parsing bench

You type an expression, and the bench tokenizes it and builds the tree on a blueprint card, with the token count, nodes, depth, time and value. The **Recipe** picks the technique (**Descent**, **Pratt** or **Shift-reduce**) and whether `^` groups to the left or to the right. The **Step by step** slider rewinds the build **By token** or **By reduction**, and the tree is redrawn only up to that step.

![The parsing bench with 2 * (3 + 4) - 10 / 5 parsed by Pratt: the tokens, the finished tree on the blueprint card, the step slider and the recipe, and the inspector evaluating the tree from the leaves up](../../screenshots/courses/parsers/bench.png)

Switching the technique changes the order in which nodes appear, top-down for descent and Pratt and leaves first for shift-reduce, while the final tree stays the same. Because `calc.gram` is left-recursive, **Descent** stops with a stack overflow after `expr()` calls itself without consuming a token; Pratt and shift-reduce take the grammar as it is. The inspector reads the finished tree from the leaves up to the result.

## Scanner library

The reference page for the objects in every exercise: how each EBNF construct becomes code (9 patterns), a table of methods by whether they move the cursor and what they do on a mismatch, **Which one to use?** for 6 situations, 5 **Common mistakes**, each of the 10 `Scanner` methods with what it does, what it returns, when to use it, an example and a warning, and how `TokenStream` differs from `Scanner` in 8 methods. The **Cursor lab** applies `peek`, `check`, `match` and the others to a text you type and shows where the cursor moves. **View library source code** opens the TypeScript of the library itself.

## Shortcuts

| Shortcut | Action |
| --- | --- |
| ⌘1 to ⌘4 | Overview, Grammar, Parsing Bench, Scanner Library |
| ⌘[ and ⌘] | in a chapter or an exercise, the previous and the next page in sidebar order; on any other screen, back and forward |
| ⌃⌘← | back to the screen you came from |
| ⌘↩ | Test in an exercise, Parse on the bench |
| ⌥⌘← and ⌥⌘→ | previous and next step in Try it |

## How it's checked

```bash
swift test --filter ParsersCoreTests
```

The course's tests in the learn-things repository check, in both languages, that:

- every exercise's reference solution passes all its tests and the starter code fails them;
- 328 plausible wrong answers per language, covering all 32 exercises, are each refused by at least one test;
- an infinite loop in student code times out only its own test, and a left-recursive rule is detected;
- the three bench techniques build the same tree, `^` associativity changes it, errors point at the token, and the left-recursive grammar sends recursive descent into its loop;
- the expected value of every test in the last module is what the engines behind the chapters' figures compute;
- the diagram engines match the guide: the 12-state SLR table, the LL(1) and LR traces, both derivations Earley keeps for an ambiguous sum, packrat calls growing linearly, the three recovery strategies, and the seven Pratt forms giving the same trees;
- a runaway diagram evaluation is stopped by the watchdog, and inputs over the limit are not run;
- the chapters, diagrams, exercises, tests, hints and library have the same shape in both languages, with no Portuguese left in the English content and no English in the Portuguese;
- opening the course with `-test` leaves the saved progress byte for byte as it was.

## How it's built

The engine lives in [`Sources/ParsersCore`](../../../Sources/ParsersCore): the EBNF reader and grammar analysis, the exercise runner on JavaScriptCore (TypeScript stripped by Sucrase, a watchdog for loops), the guide engine (`GuideEngine` and its extensions), and the bench's three parsers in `Workbench`. The screens, one file per diagram, are in [`Sources/ParsersUI`](../../../Sources/ParsersUI). The content is in [`Resources/parsers`](../../../Resources/parsers), in `en/` and `pt/`.

The Portuguese chapters and exercises are extracted from two HTML pages that came before the app, kept in `tools/parsers/sources`; the English ones are a translation kept by hand:

```bash
node tools/parsers/extract-guide.mjs
```

```bash
node tools/parsers/extract-playground.mjs
```
