# Vim mode in the code editors

Ported from Rede Lab (`~/Learn/rede-lab`) on December 21, 2026, with the same behavior as there.
It applies to every editable `CodeEditor`. Notes, the Playground's standard input and the HTTP
text fields stay out.

## Decisions

- **Nothing beyond what Rede Lab has.** No `gc`, `sa`/`sd`/`sr` or `:w`. The seven readings about Vim
  stay there; here there is a command sheet, in Help ▸ Vim Mode Commands.
- **Off by default**, in `SettingsKey.vimMode` (⌥⌘V). Relative numbering
  (`SettingsKey.relativeLineNumbers`) comes turned on and only applies with it.
- **`y` also copies to the Mac; `d`, `c` and `x` don't.** `p` uses the engine's register, a single one for
  all editors (`VimRegister.shared`), and `"+p` pastes from the Mac.
- **Several editors on one page** (`sharesPage`, the SQL cards): the bar's height is reserved in
  all of them, so the page doesn't jump, and the text, the cursor and the relative
  numbering only appear in the one that has focus.

## Where it is

| File | What it does |
|---|---|
| `LearnCore/Vim/VimEngine.swift` | modes, command grammar, repeat and undo |
| `LearnCore/Vim/VimBuffer.swift` | motions and text objects |
| `LearnCore/Vim/VimText.swift` | the protocol the engine uses to read and change the text |
| `LearnUI/VimController.swift` | AppKit keys, clipboard, undo, block cursor |
| `LearnUI/VimStatusBar.swift` | the mode bar |
| `LearnThings/VimHelpSheet.swift` | the command sheet |

The engine doesn't import AppKit, and its tests use a fake text.

## What the engine follows from Vim, and what it doesn't have

- The line break at the end of the file is not a line: text that opens with one (`endsInBreak`) keeps it,
  and `G`, `dd`, `yyGp` and `}` stop at the last written line.
- `R` and the operators `=`, `gu`, `gU`, `g~`, `gq`, `gw` and `g?` don't exist. The engine reads the whole command (the
  text of `R` up to Esc, the operator's motion), changes nothing and says so in the bar: without that, the rest of the
  sequence turned into commands. On a selection, `gu`, `gU` and `g~` act as `u`, `U` and `~`.
- In relative numbering, lines with an error mark keep the real number, which is what the message says.

## What the editor does outside the engine

In Insert mode the one typing is the `NSTextView`, and the engine finds out what was typed by comparing the text.
That only holds while the cursor doesn't move away, so:

- a cursor that moves without the text changing (arrows, click) calls `resumeInsertion`: another insertion starts;
- what moves the cursor and is still typing (Enter between `{}`, autocomplete) goes inside `typing { }`;
- what changes the text without being typed (⌘/, line indentation) goes through `editWithoutTyping`;
- replacing the whole text (Reset, examples) calls `leaveInsert` first.

## How it is checked

`VimEngineTests` compares the engine with this Mac's Vim on 2,457 cases (`VimCases.json`) and with the 2,247
from the Text editor course (`Resources/editor/js/vimcases.ts`). `tools/vim/cases.py` generates the cases, and
also draws random ones: `VIM_CASES=sorteio.json swift test --filter Vim`.

Eleven commands from the course cases still diverge from Vim, almost all around `u`. They are in the test's
`differences` list:

- the cursor position after `cjX` and `u`, and after `dd`, `u` and `⌃r`;
- `xjxu`, `xjxuu` and `xxuu⌃r⌃ru`: an `x` that deletes nothing doesn't count for `u`;
- `xcwX<Esc>.uu`, `xiX<BS><Esc>u` and `xch<Esc>u`: a change that leaves the text the same pushes nothing, and in
  Vim `u` spends it;
- `jdi"k`, `ci"X<Esc>jw.` and `d3wG5.gg.`: the object that fails keeps the desired column, an `X` that deleted
  nothing doesn't become the change of `.`, and the count given to one `.` doesn't apply to the next.

The other seven on the list are the editor's auto-indent, which is on purpose. In the random runs one more
difference shows up, also on purpose: copying an empty range (`yh` at the start of the line) doesn't erase what was already
copied, because the register is the Mac's clipboard.
