# Rust course gotchas

What cost time in the Rust course (some of it when it was still a separate app) and the rule that
keeps it from happening again. Read the root `gotchas.md` too, because screens, editor and progress
belong to `CodeUI` and to the app.

## rustc

- **The compiler's suggestion is not always the one the text expects.** For `printn!`, rustc
  suggests `print!`, not `println!`; the example became `prinltn!`. For `const X = 10;`, the `help`
  suggests `: i32`, and the exercise's functions use `u32`: it became a hint. Rule: before writing
  "the compiler suggests…" in a chapter, an instruction or a hint, run the example through rustc
  and read the message.
- **libtest's JSON output only exists on nightly.** `RustRunner` reads the text output: each
  test runs in its own process (`--exact tests::name --test-threads 1`), and it looks for
  `---- tests::name stdout ----`, `panicked at file:line:column` and the `left:` and `right:`
  lines. Tests are written as `assert_eq!(actual, expected)` so that `left` is always the
  learner's value.
- **Tests come in through `#[cfg(test)] mod tests;`, on a line at the end of the learner's file**,
  without quotes: a `#[path = "…"]` closed the string the learner had left open and created errors.
  Line numbers match the editor's, and `Diagnostic.within` moves an error that lands on the added
  line back to the end of the learner's code.
- **libtest holds on to what `println!` writes.** A loop that prints forever looks like one that just
  doesn't finish. Whatever exceeds the time limit runs again with `--nocapture` for 1 s.
- **Notes that point into the standard library carry `/rustc/<commit hash>/library/…`.**
  `Diagnostic.parseRustc` (RustCore) strips the prefix; `library/alloc/src/macros.rs` is left.
- **A correct solution now and then showed up as "ended abnormally (code 0)".**
  The pipes were read with `readabilityHandler` and, when the process ended, the rest with
  `readDataToEndOfFile`. A handler still running had already taken the last chunk, the
  `test ... ok`, out of the pipe without having stored it yet. It only happened in the VM, which is
  slower: on the Mac the regression test passes even with the old code. Today `ProcessRunner`
  (CodeCore) reads each pipe to EOF and only builds the result after both reads; if you touch it,
  run several solutions in the VM.
- **Examples without `fn main` are wrapped in an `fn main() {` on the line above**
  (`RustLanguage`). The error's line numbers end up one ahead of the block's. Since the block shows
  no line numbers, it stayed that way; if it ever shows them, put the `fn main() {` on the same line
  as the first statement, as Go does.

- **The `rustc --explain` text uses reference links** (`[shadowing]`, with the address at the end).
  `Diagnostic.resolvingLinks` turns them into ordinary links; without that the brackets showed up.
- **Clippy does not run the program.** `RustRunner.clippy` returns a nil `process` even on success; a
  faked process made the Playground say "ran in 0 ms".
- **An `f64` as a `HashMap` key gives two different errors.** With the type written out
  (`HashMap<f64, i32>`), `insert` and `get` give E0599 ("its trait bounds were not satisfied"). With
  the type inferred or `HashMap::from`, it is E0277.
- **C's `abs(i32::MIN)` returns `i32::MIN` itself** on this Mac, in debug and release, and `man abs`
  calls it undefined. For an example `safe fn`, `fabs` works: it answers for any `f64`.
- **A panic inside the library points to `/rustc/…/library/…`** (an `iter().sum()` that overflows).
  The learner's line only comes from a backtrace, with `-C debuginfo=line-tables-only`:
  `callersOfLibraryPanics` recompiles only then.
- **The name of the wrong version in a test-writing exercise is in the test itself**, on the first
  line of the `#[should_panic]`: `// Wrong version: …`. `FeedbackTests` requires one on each.
- **A note's `reserving:` is never the note.** The HashMap figure returned the measuring text when the
  field was empty, and the learner read it. A field you can type in needs an answer for empty, space,
  emoji and long text.
- **Two handles in the same place: only the top one gets the pointer.** What decides which one moves
  is the direction of the drag (`TextCut.drag`); limiting each by the other locks the figure at the
  end.
- **Swift's `==` treats "ã" and "ã" written as two code points as equal; Rust compares bytes.** Text
  typed into a figure that counts bytes goes through `precomposedStringWithCanonicalMapping`.
- **A figure with examples of different heights uses `SameHeight`** (`FigureParts`), not a loose
  `.id`: the step buttons stay put when you switch examples.
- **rustfmt reports a syntax error as loose text.** Format asks rustc for the messages
  (`RustRunner.format` returns `.unreadable`), and rustc gives them with the line.
- **The order of fields in memory is measured, not deduced.** For `{ a: u8, b: u64, c: u8 }`, this
  rustc puts `b` at 0 and the `u8`s in the order written, `a` at 8 and `c` at 9.
  `RustBasicsFigureTests` checks the six orders with `offset_of!`; if a new rustc changes it, that is
  what will tell you.
- **One missing `;` does not hide the errors after it**: rustc recovers and carries on. One missing
  `)` does hide them, and it is the one to use to show that the next stage did not run
  (`compile-pipeline`).
- **`dyn PartialOrd` does not exist** (E0393: the trait takes its own type as a parameter). An example
  comparing generics with `dyn` needs another trait.

## Package tests

- **`let x = await …` cannot be global in a test file.** Swift refuses ("'async' call cannot occur in
  a global variable initializer"). The search for rustc in
  `Tests/RustCoreTests/CourseTests.swift` is synchronous, with `Process`, over
  `RustToolchain.candidates()`.
- **The wrong answers are `.rs` files inside `Tests/RustCoreTests/WrongAnswers`.** Without
  `exclude: ["WrongAnswers"]` on the test target in `Package.swift`, SwiftPM warns about unhandled
  files on every build.
- **`swift test` also builds the app.** A change in `RustCore` that breaks the interface (a new
  language parameter, for example) prevents any test from running until `RustUI`, `CodeUI` and
  `LearnThings` compile again.
- **The Rust tests take about 75 s** with both languages (they took half that): every solution,
  starter code, wrong answer and prediction is compiled by rustc once per language. To run only
  those: `swift test --filter RustCoreTests`.

## Interface

- **In the minimum window, the toolbar path competes with the buttons for space.** With the full
  chapter name in the exercise path ("3. Types, functions and expressions › Oven time"), Test went
  into the overflow menu (») at 1160 pt. The exercise path shows only "Chapter 3" (`CourseModel`, in
  `CodeUI`). Rule: check the toolbar at the minimum width, with the sidebar and the inspector open.
- **Title and function name side by side squeezed the title into four lines** in the test detail.
  `TestPanel` uses `ViewThatFits(in: .horizontal)` with both forms, and `fixedSize()` on the pieces
  of the side-by-side form: without it, the function's `lineLimit(1)` truncates and the first form
  always "fits".
- **`anchorPreference` on a parent wipes the children's for the same key**, instead of adding to it.
  The row in the memory drawing marked its own rectangle and dropped the one for the dot inside: no
  arrow had a start, and nothing warned. On a parent, use `transformAnchorPreference`, as
  `MemoryDiagramView` does.
- **In a prediction, the program cannot sit in a `VSplitView`**: it splits the height in half, and
  nine lines of code pushed the explanation and rustc's output below the fold. The program does not
  change, so it gets the height of its lines (`PredictPanel`).
- **A `fixedSize()` that is too wide stretches the whole column**, and the chapter shows up cut off
  on the left in the minimum window, from the title down. It was a 31-cell heap text in chapter 14.
  The drawing now has `ViewThatFits` with a form that scrolls sideways. Rule: photograph every
  chapter at the minimum width after adding drawings; the drawing test limits blocks to 18 cells.
- **`-test` writes progress to a temporary file** (`LearnResources.testProgressURL`), so every
  screenshot taken with it starts with zero solved exercises, and the sidebar shows "0 of …" even
  with saved progress. No progress is lost.
- **`lineLimit(3, reservesSpace: true)` reserves nothing for an empty text.** Put underneath, hidden,
  the longest text the spot will receive (`WrappedOutput`, in the `?` figure).
- **A figure's program has a language too.** The English figures showed `String::from("oi")`, because
  only the names went through `lang.t`. Quoted strings go in as well; the figure test runs in both
  languages.
- **This course's figure files share a module.** A common name (`LinkArrow`, `CodeText`) may already
  exist in another file: search before creating it. What several figures use is in
  `BasicsKit.swift`.

## Content

- **A `rust,ignore` block goes through no compiler anywhere.** The Serde and Tokio ones need the
  internet to download the crates and were never compiled here. Whoever changes one of them compiles
  it first in a separate `cargo` project.
- **Count bytes, not letters, before writing a test with an accent.** `"céu".len()` is 4, and the
  "tie" test with `"mar"` came out wrong in the first version.
- **An exercise whose starter file does not compile is Make it compile**, even if it also asks you to
  write function bodies. The `starterFails` test requires that.
- **The chapter reader only has `## ` headings.** A `###` showed up as text, hashes and all. The
  `headingsAreSecondLevel` test rejects other levels.
- **A range in an example can also cut through a letter.** `&"olá mundo"[..3]` lands inside the `á`
  and panics: the example test caught this in the slices chapter itself.
- **The error from a `?` depends on `parse` knowing the type.** With `let n: i32 = text.parse()?;`
  in a function with another error type, rustc infers the type from the `?` and gives a confusing
  E0271 ("type mismatch resolving `<i32 as FromStr>::Err`"). With `text.parse::<i32>()?`, the error
  is the clear E0277 ("`?` couldn't convert the error"). The `starterFails` test checks the code that
  the concept and the "E0xxx says…" hints cite.
- **Forbidding only `for` in a Refactor lets a `while` through** with the same indices and
  accumulators. When the subject is "no loop", forbid `for`, `while` and `loop`, and write a wrong
  answer with the obvious escape.
- **A size comparison in bytes passes tests without accents.** The wrong answer with `len()` in
  `mais-longo` passed until a tie test between `"lua"` and `"céu"` went in.
- **The memory drawing does not show the names of the heap blocks**: only the arrows from the stack.
  A label like "Box for b" talks about an invisible name; write the content (`Item(2, Box ↓)`).
- **State the error code in the block's opening** (`rust,compile_fail,E0382`) whenever the text cites
  the code: the test checks it against rustc, and an example that started giving a different error
  does not go unnoticed.
- **An effect the instructions require needs a test that observes it.** In `executar-futuro`, removing
  the `wake_by_ref()` passed both tests, because the executor with `Waker::noop()` polls again without
  waiting for the signal. The test now calls `poll` with a waker that counts the signals. For each
  requirement in the instructions, write the wrong answer that leaves out only that one.
- **Test the largest value the type accepts, not a value near it.** Fibonacci computed one term too
  many and overflowed on the 93rd, the largest that fits in `u64`; the test stopped at the 90th. The
  bank debited the source and overflowed on the credit with the destination at `i64::MAX`. Every
  calculation that can overflow goes into the validation (`checked_add`) before changing any state.
- **`f64` with `.round()` gets exact halves wrong.** `29.0 / 200.0 * 100.0` is `14.499999999999998`.
  When the instructions talk about rounding, say what happens at the half and test a tie.
- **What an `export` writes has to come back through `import`, for every accepted input.** A title
  with `\n` split the task into two lines. The round-trip test uses the odd inputs (line breaks, `|`,
  accents), not only the common ones.
- **A hint with code uses the names from that language's starter file.** The English hints cited
  `files` and `amount`, and the starter file still had `arquivos` and `valor`; copying gave E0425.
  Make the solution use the hint's expression, as it is, so that `solutionPasses` compiles it in the
  right place.
- **The `concept` gives away the answer.** "Futures are lazy" solved the prediction. The `CodeUI`
  screens only show it after you solve, answer or view the solution
  (`ExerciseProgress.showsConcept`); a new screen goes through that rule. The title has no such
  protection: name the subject in it, not the conclusion.
- **The order of a `HashMap` with two keys comes out right half the time.** A wrong answer that did
  not sort passed by luck. An ordering test uses about eight keys and none of them already in the
  right order.
- **"No `unwrap`" in the instructions only counts if something enforces it.** `forbidden` also works
  in Make it compile and Write, as long as the starter file does not have the word outside comments.
- **A forbidden word is checked before compiling; a required one, after the tests.** In a Make it
  compile, `forbidden` with a word from the starter file hides the rustc error the exercise teaches:
  remove the word from the starter file (it was the `mut` in `sombreamento`).
- **`required` with a word the starter file already has enforces nothing.** The constant in `forno`
  is there, declared, even with 40 written in the functions. Give the rule a `pattern` (a regular
  expression over the code without comments or strings) that only matches the use, and put in
  `RightAnswers` the answers that are right in another way, so the rule does not reject them.
- **A rule's `word` is what the learner reads; the `pattern` is what is searched for.** With `let` in
  `word`, the card said a `let` was missing in code full of them. Give `word` the name of the
  construct ("a let with a repeated name"). For a forbidden word, use code that works in both
  languages (`[i]`, `x =>`): parity compares the `word` of forbidden ones even when there is a
  `pattern`.
- **A forbidden construct has more than one form.** Forbidding `_ =>` let `outra =>` through, which
  catches the rest the same way; forbidding `.len()` let through an index counted with
  `.iter().count()`. And an empty `unsafe {}` met the requirement for `unsafe`: the `pattern` asks
  for the read inside it.
- **The position of the right answer in predictions varies** (`answerPositionsVary`). To reorder,
  change the order in both languages and keep the `id`s, which are what progress stores.
- **A prediction option must not explain itself.** "Does not compile: E0308, the condition must be
  `bool`" was the only one with a reason, and it was the right one. Either several options carry a
  reason, or none does.
- **"Use X" in the instructions needs `required`.** `limpar-fila` asked for `retain` and accepted a
  loop with `remove(i)`; `tuplas` asked for `divide` and accepted repeating the calculation.
- **"Without allocating" is measured, not forbidden by name.** With `to_string`, `to_owned` and
  `String` on the list, `format!` passed in `sem-alocacao`, and `vec![]` in `sem-coletar`. The test
  file declares a `#[global_allocator]` that counts the thread's allocations, and a test expects
  zero.
- **When the instructions do not say whether something counts, the tests accept both.** The history
  in `proj-banco` rejected whoever logged the opening of the account. The test now measures how much
  the history grew after opening the accounts, and the instructions say that this entry is optional.
- **A rule's `reason` is a full sentence, with a capital and a period.** It appears on its own on the
  rejection card. `ruleReasonsAreSentences` checks it, in Rust and Go.
- **The solution passes with no warnings at all.** A macro's test file had a leftover `use super::*`,
  and every learner got "1 warning" from a file they did not write. `solutionPasses` rejects warnings.
- **A memory drawing next to code has to be of that code.** A drawing showed `dados` on the heap and
  the example used an array, which lives on the stack.
- **Bold and italics on the same line confuse `portugueseHasNoEnglish`.** It strips `*italics*` by
  pairs of asterisks, and the ones from `**bold**` throw the pairs off: the rustc message quoted
  afterwards counts as forgotten English. Put the two in separate paragraphs.
- **A `while n >= 0` with `n: u32` compiles**, with the `unused_comparisons` warning, and so does not
  work as the starter file of a Make it compile. `contagem-ate-zero` starts from `while i`, which is
  E0308, and the `n >= 0` stayed in the hints.
- **A "largest" test needs a case where the largest is the starting point.** Starting the maximum at
  `0` or at the bottom of the range, with `>`, passes as long as someone is above it. Test a score
  equal to the minimum.
- **`to_ascii_lowercase` passes any test whose capitals are all unaccented.** `"ação"` is already
  lowercase: what catches the shortcut is `"Água"`. The same goes for Go, with `c + 32`.
- **Rewriting a file only shows by saving twice, the second time with fewer things.** With a single
  `save_config`, appending at the end or writing over without truncating the rest gives the same
  file.

## Two languages

- **The course exists twice, with the same ids** (`Resources/rust/en` and `Resources/rust/pt`).
  One extra chapter, example, test, hint or prediction answer on only one side breaks
  `Tests/RustCoreTests/LanguageTests.swift`. If you change one, change the other in the same commit;
  the block tags (`rust,compile_fail,E0382`, `memoria`, `pastas`) are the same in both.
- **The learner's file can have an English name of its own.** `exercise.json` accepts `"file"`
  (`oven_time` for the id `forno`), and the test module is `tests` in both languages
  (`RustLanguage.testModule`). The grader reads each test's name from the file itself, so nothing in
  Swift may cite a fixed test name.
- **A prediction that prints prose has a different expected output in each language**, and the
  `answerMatchesTheCompiler` test runs rustc on both versions. Translating the `println!` text
  without translating the `expect` fails the test, which is what we want.
- **The wrong answers are in `Tests/RustCoreTests/WrongAnswers/<language>/<id>/`, with the same file
  names on both sides**; the test checks the mirror.
- **The leftover-language detector has known false positives**: `from` in Portuguese (it is the name
  of the `From` trait) and English words between double backticks or in the italics of a quoted rustc
  message. It ignores code and quotations; if it flags a legitimate word, adjust the exception list
  (`Leftovers`, in `LanguageTests`) instead of rewriting the sentence.
- **rustc changes the wording of messages between versions.** 1.100 writes *end byte index 2 is not a
  char boundary* and *borrow of moved value*; old quotations in the text became wrong. The text quotes
  the message in English in both languages, because that is what the learner sees.
- **The Playground projects are in `Resources/rust/<language>/playground/<id>/`**, with real files
  and the same ids in both languages; `index.json` gives the order, and the first is the code the
  Playground opens with. Only `.rs`, `Cargo.toml` and `stdin.txt` go in: any other file makes the
  whole list fail to load (`PlaygroundLibraryTests` catches it). Every `Cargo.toml` is identical to
  `PlaygroundWorkspace.defaultCargoToml`; if the Rust edition changes, change the 14 files too.
- **The explanations of rustc's errors** are in `glossary.json`, with the code (`E0382`) as the id.
- **Switching language switches the progress file** (`progresso.json` in Portuguese, the usual name;
  `progress-en.json` in English, both in
  `~/Library/Application Support/LearnThings/rust/`). `ProgressStore.switchFile` (CodeUI) goes
  through `ProgressFile.move`, which writes right away what was pending in the old file before
  reading the new one: without that, the deferred save wrote one language's progress into the
  other's file.
- **`-lang en|pt` applies only to that run** (it comes from the `UserDefaults` argument domain, in
  `AppLanguage.resolve`); the menu choice is stored in `appLanguage`. With `-test`, nothing is saved.
- **The system menus (Edit, Window) only change language on the next launch**: AppKit reads
  `AppleLanguages` once, and `AppLanguage.save` writes the language there. The menus the app declares
  change right away; `-lang` applies to the system ones in that run.
- **In the minimum window, the English titles are longer**: the concept next to the exercise title
  turned into "c…". Now it disappears when it does not fit whole (`ViewThatFits`, in
  `ExerciseView`). Check the minimum window in English after touching headers.

## Figures and checked facts

- **`drop(guard)` before the `.await` does not make the future `Send`.** The compiler looks at the
  block the guard was declared in, not the last time it was used: only a block of its own, closed
  before the `.await`, solves it. The advice to use `drop` appears in a lot of material and does not
  compile.
- **`Rc` count, future size, `RefCell` flag: the figure states, rustc checks.** The data lives in a
  `nonisolated` type of the figure, and the test (`RustProbe`, in `RustCoreTests`) builds the program
  with the same values, runs it and compares the output. If you change the figure's example, run the
  chapter's `*FigureTests`.
- **The size of a future and of a closure is the compiler's choice**, with no promise across versions.
  If the figure's test breaks after a `rustup update`, fix the number in the figure.
- **The long `Box` list only overflows the stack without `-O`.** With optimization the `drop` becomes
  a loop. The text says "compiled without optimization"; do not remove it.
- **`fix` means "does not compile"**: the course test rejects a `fix` whose starter compiles. An
  exercise that compiles and is wrong is `write`.

## VMPal VM

- **An alert from another crashed app in the VM makes `screencapture -l` fail** with "could not
  create image from window", even with the right window id. Close the alerts (a "Parsers quit
  unexpectedly" from another session, here) before taking screenshots.
- **The VM's screen sleeps and `screencapture -l` fails** with the same "could not create image",
  after a few idle minutes. A `caffeinate` fixes it, but not with `&` inside a `vmpal_exec`: it dies
  when the command ends. Run `/usr/bin/caffeinate -d -t 7200` itself as a `vmpal_exec` job, with
  `waitSeconds` 0 and `timeoutSeconds` greater than the `-t`, and check with `pgrep -l caffeinate`.
  If the screen already went to sleep, move the mouse with `vmpal_act`.
- **`vmpal_send_files` opens a Finder window** on the VM's Desktop, on top of the app. Close it with
  `osascript -e 'tell application "Finder" to close every window'` before taking screenshots.
- **The VM has the Command Line Tools**, which rustc uses to link the executable. Installing Rust on
  it is just `rustup` with `-y`. Before installing, you can photograph the real "rustc not found"
  state, without `-toolchain missing`.
- **A memory drawing uses the names from the example next to it.** Two of them showed variables that
  no code in the chapter had. The test checks the shape of the `memoria` block, not the names: reread
  the example when you touch the drawing.
- **A syntax error almost never has a code.** The glossary picks the explanation by the message
  (`ErrorGlossary.patterns`), and `RustSyntaxGlossaryTests` provokes each one on the installed rustc:
  when you update Rust, a message that changed its wording fails there.
- **The instructions say everything the test demands.** An error message compared with `assert_eq!`
  rejects whoever wrapped it with context; `contains` demands what the instructions ask for.
- **A limit is tested at its neighbors, not only far from it.** The bonus of up to 10 had tests with
  0, 3 and 255, and 9 became 11 without anyone noticing.
