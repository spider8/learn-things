# Go course gotchas

What cost time in the Go course (some of it when it was still a separate app) and the rule that
keeps it from happening again. Read the root `gotchas.md` too, because screens, editor and progress
belong to `CodeUI` and to the app.

## go and its messages

- **Go has no error codes.** The glossary matches on a fragment of the message: the patterns and
  their order are in Swift (`patterns`, in `Sources/GoCore/ErrorGlossary.swift`), the text in
  `Resources/go/<language>/glossary.json`, with the same ids. A new entry needs the pattern in Swift
  and the id in both JSON files (`GlossaryFilesTests` checks). The first entry that matches wins: a
  generic one (`cannot use`) must come after the specific ones (`does not implement`,
  `overflows`), or it swallows the others. The `glossaryPrefersSpecificMessages` test checks the
  three that have already clashed.
- **A glossary fragment that is too short explains the wrong error.** `does not satisfy` also caught
  the type outside a constraint (`string missing in int | float64`), and `format %` caught the
  `String()` that calls itself (`causes recursive`). Run the error through `go`, read the whole
  message and put the special case before the general one, with the real message in
  `glossaryPrefersSpecificMessages`.
- **The Playground examples are in `Resources/go/<language>/playground`**, with the same file names
  in both languages. The order in `index.json` is the order in the inspector, and the first is the
  code the Playground opens with. Titles cannot repeat (the inspector uses them as identity);
  `PlaygroundSampleFiles` (in `PlaygroundSamplesTests.swift`) checks.
- **The same error comes out with and without a header.** Inside `go test -c` and `go build`, the
  messages come after `# exercise` (compilation) or `# [exercise]` (vet), with `./` before the file.
  `go vet .` run on its own writes no header and no `./`. `Diagnostic.parseGo` receives
  `vetIsWarning: true` when the whole output is from vet; without that, the Playground's warnings
  became errors and disappeared from the filter.
- **Index out of the array (compilation) and index out of the slice (panic) look alike.** The
  compiler says `invalid argument: index 5 out of bounds [0:3]`; the runtime, `index out of range [3]
  with length 3`. The `out of range [` pattern matched both: the compilation one was left with only
  `out of bounds`.
- **`go test -c` runs vet first.** A `Printf` with the wrong verb keeps the tests from running, and
  the panel shows it as "does not compile" with the text explaining that it was vet. The "Make it
  pass go vet" exercises depend on this.
- **vet writes types with the app's module name** (`exercise.Score contains sync.Mutex`), which the
  learner never saw. `parseGo` strips the prefix.
- **Messages with continuation lines.** `have (number)` / `want (int, int)` come on tab-indented
  lines after the message; the parser joins them to the message above.
- **Go's column counts bytes.** The `^` in the snippet converts to characters (and tab = 4 spaces)
  before drawing, or a line with an accent misaligns the mark: that is
  `Diagnostic.snippet(..., counting: .bytes)` in `CodeCore`.
- **`int(7.9)` does not compile.** Converting a constant with decimals to an integer is an error
  (`truncated`); the chapter's example uses a variable.

- **`go build` of another package exits with 0 and writes a file.** With `package util`, `-o` gets a
  library without execute permission, and opening it showed a `SpawnError` on screen.
  `GoRunner.notMain` looks at the `package` line before running and uses the `go run` wording
  (`is not a main package`). rustc does the same with `#![crate_type = "lib"]`, and `RustRunner`
  checks that the file is executable.
- **Every new explanation is provoked on the real `go`.** `GlossaryProgramTests` keeps the snippet
  that causes each message: when Go changes a sentence, it is the test that fails, not the learner
  who is left without an explanation.
- **`cannot use` is also the start of a syntax error.** `if x = 2` gives `cannot use assignment x = 2
  as value`, and `if x := 2`, `cannot use x := 2 as value`, with the learner's code in the middle:
  only a regular expression separates this one (`definesInCondition`).

## Chapter examples

- **A message can cite a second position** (`./main.go:14:3: inner declaration of var total int`),
  which also has to become the block's line. `localize` fixes both.
- **The header goes on the same line as the start.** `package main; import (...); func main() { `
  stays on line 1, so that error line numbers match the block's. But then the error snippet and the
  Playground showed that header: `CodeExample.localize` (in `GoLanguage.swift`) removes the header
  from the snippet and fixes the column on line 1, and `editable` gives the Playground the formatted
  program.
- **Declarations in the middle of loose statements.** A method cannot sit inside `main`. Functions,
  types and constants declared in a block with loose statements go after `main` (only those lines
  change number; constants go along because the functions may use them). A block with only
  `var`/`const`/`func`/`type` stays entirely at package level, with an empty `main`; a `var`
  followed by statements stays inside `main`.
- **Automatic imports ignore comments and strings.** `// strings.ToUpper` does not import
  `strings`; otherwise the example does not compile because of an unused import.

## Content

- **An example cited in the middle of the text also has to compile.** `uint8(250) + 10` appeared as
  an example of arithmetic that "wraps around", but it is constant arithmetic and the compiler
  rejects it. What the text claims about a piece of code is checked by running the piece, even when
  it is not in a block.
- **The course talks about three versions of Go.** The modules declare `go 1.25`
  (`GoToolchain.languageVersion`), the app accepts 1.25 and the one installed here is 1.27. A new
  language feature (`new(value)` from 1.26, generic methods and promoted fields in literals from
  1.27) only goes in as text, stating the version; a new library feature (`errors.AsType`, 1.26)
  too, because the example would not run on Go 1.25.
- **An exercise test needs a wrong answer that it catches.** Six tests accepted plausible answers:
  reading without a lock (the reads came after the `Wait`), a `Sleep` for the whole deadline, a
  filter in place, `v == nil` instead of `len(v) == 0`, an error message with the text already
  normalized, an empty name grouped. Each one became a file in `Tests/GoCoreTests/WrongAnswers`.
- **Checking the total does not prove there were goroutines.** `return sum(v)` passed in "Adding up
  in two halves". When the instructions ask for concurrency, the function the learner calls is a
  package variable (`var sum = func…`), and a test swaps it for one that announces it has started
  and waits to be released: both halves have to start before the 1 s deadline. In that test, a
  goroutine left over from another test would call the swapped version; in the app this does not
  happen, because each test runs in its own process.
- **The instructions only talk about what the app shows.** "Read `bissexto_test.go` in the test
  panel" sent the learner looking for a file no screen opens. `instructionsDoNotCiteTheTestFile`
  rejects it.
- **The right answer in predictions changes position.** None was the first option, and picking the
  second got 11 out of 20 right. `answerPositionsVary` requires every position to be used and none in
  more than a third. Progress stores the option's `id`, so reordering loses no answers; change the
  order the same way in both languages (parity checks).
- **A folder tree is a `pastas` block, and a struct in memory, `alinhamento`** (`FolderTree` and
  `StructLayout`, in `LearnCore`). In the tree, two spaces per level and `/` at the end of every
  folder. In the struct, only the field, the type and its bytes: the padding and the total come out
  of the calculation, so do not write them. The names and types are those of the example next to it,
  which nobody checks.

- **"The order changes on every run" has to be counted.** In the old goroutine example, the same
  output came out in 398 of 400 runs: `main` finished before the goroutine started. Run it a few
  hundred times before claiming that something varies, or that it never varies.
- **A block that uses `runtime` and measures memory has to be a whole program**, with `package main`
  and a package variable that receives the result. Inside a loose block, the compiler leaves the
  value on the stack, and the allocation count comes out zero.
- **A panic in the body of a `for range` over an iterator does not make `yield` return `false`**: it
  goes through the iterator, and only the `defer`s run. The text once said the opposite.
- **A fix exercise does not work for a defect that compiles** (the inner `nil` map, the ignored
  `yield` result): the `starter.go` of a `fix` has to fail to compile. In those cases, make a
  `write`.
- **An exercise that asks for a new slice has to change the result and look at the original.** Just
  calling the function and checking `v` let through whoever returns `v` itself when there is nothing
  to remove.
- **Every figure with a program goes into `CheckedPrograms.all`**
  (`Sources/GoCore/Figures/CheckedProgram.swift`), with the output it shows: `FigureProgramTests`
  runs each one through `go` and compares. What the figure computes on its own (bits of a rune, size
  of a struct, where the `;` goes) has a test that does the same calculation in Go.
- **A fix exercise has to not compile.** `erro com tipo e valor nil` and `limite da fatia` are
  defects that compile: they became write exercises, with the wrong code as the starting point.
- **A figure can give away an exercise from the same chapter.** The loop variable one used `defer`
  and showed the output of `defer-no-laco`. Before choosing a figure's program, read the chapter's
  exercises.
- **`encoding/json` matches the field name ignoring case.** An exercise about tags where the key is
  just the name in lowercase passes with no tag at all; the key has to be different (`page_count`
  for `Pages`).
- **A test's braces have to balance even inside strings.** `everyTestCanShowItsCode` counts `{` and
  `}` across the whole function: a truncated JSON, or the message `invalid character '}'`, fails it.
  Use a JSON that is wrong in some other way.
- **Forbidding `switch` does not forbid asking for the type.** `if r, ok := f.(Rectangle)` is the
  same switch; the type assertion is forbidden by the `pattern` `\.\s*\(`.

## Figures

- **What a figure claims is a model in `Sources/GoCore/Sketches`, compared against `go`.**
  `SketchTests` writes a program from the model (every sequence of send, receive and close; the 64
  combinations of two bits; the packages in the `init` figure), runs it and compares line by line. A
  program shown in a figure goes into `FigureProgram.all`, and its output is checked.
- **The clock in the concurrency figures is that of `testing/synctest`.** Measuring "70 ms with 3
  workers" with the real clock fails on a busy machine; inside the bubble, time is exact and the test
  does not wait.
- **The hidden copy that reserves the height needs its own `Namespace`.** With the same one as the
  visible drawing, `matchedGeometryEffect` carries the pieces to the copy, and the figure ends up
  empty.

- **With a precision, `%d` turns off the `0`.** `%08.2d` of 12345 pads with spaces, because for an
  integer the `.2` is the minimum number of digits. `VerbSketch` does not put decimals on an integer.
- **The caption comes from the model, not from the last button.** "Only that one stopped" appeared for
  the logging one, which keeps running, and the RWMutex one described waits that do not exist with
  1 ms. `ContextSketch.story` and `LockQueueSketch.story` say what happened, and the test checks each
  story against the drawing.

## Grader

- **A `main` package without `func main` compiles under `go test`.** The files of the write
  exercises do not need `main`; the prediction ones do, because they run with `go build`.
- **Each test runs in its own process** (`./tests.bin -test.run ^TestX$`), with 3 s
  (`GoRunner.testTimeLimit`). An infinite loop in one test does not bring down the others, and the
  learner's `os.Exit` shows up as a failure of the test it happened in.
- **A machine's first `go test -c` takes about 3 s** (it compiles the standard library into the
  cache); the following ones, less than 0.2 s.
- **The `go vet` inside `go test` is only part of vet.** It runs `printf`, `errorsas`, `tests` and a
  few others; `copylocks` (copied mutex) is left out. A fix exercise that depended on that warning
  would pass straight through. So the grader also runs the full `go vet`, in parallel, and what it
  says about the learner's file shows up as a warning next to the tests, without failing them
  (`aCopiedMutexIsAWarning`).
- **`-race` does not need clang on the Mac.** With `CGO_ENABLED=0` it compiles and reports the race
  without the Command Line Tools (checked on Go 1.27.5). The app once turned the detector off without
  them; today every exercise with `race` uses the detector. Only it catches the unlocked read in
  `Tests/GoCoreTests/WrongAnswers/<language>/contador-seguro/so-escrita.go`.
- **The `-race` report starts with the most recent access, which is often the correct one.** The app
  marked the locked `c.total++`, and the defect was the unlocked read in `Value`. `DataRace` reads
  both accesses, sees in the learner's code which one has no lock and marks that one; the message
  cites both.
- **A lock released between checking and writing is not a data race.** `-race` does not report it,
  and a test with a single balance passed almost half the time. `saque` repeats the fight over the
  last withdrawal on ten thousand accounts; with the detector, which changes the goroutines' pace,
  the wrong answer failed in 12 of 12 runs, and without it, it passed in 5 of 40.
- **`go,corrida` runs the block with `-race` and expects a race.** In the Playground, what turns the
  detector on is the first line, `// go run -race`, which the `editable` of that block already
  carries. The report only becomes a glossary explanation when stderr has `WARNING: DATA RACE`.
- **A loop without a condition has several spellings:** `for {`, `for true {`, `for ; ; {` and
  `for i := 0; ; i++ {`. The rule is a `pattern` with all of them, and recursion, which escapes the
  `for`, goes in `required`.
- **A forgotten `Lock` and a channel with nobody on it give the same message.** The runtime says
  `all goroutines are asleep` in both. The state of each goroutine (`[sync.Mutex.Lock]`,
  `[chan receive]`) separates the cases, and the sentence about the `Lock` that the app adds picks
  the `panico-deadlock-mutex` explanation.
- **An error in the test file is not from the learner's file.** When the signature changes, what
  fails to compile is the test. `Diagnostic.ofExercise` marks those diagnostics as `.tests`, with no
  glossary explanation (this applies to Rust too).
- **A binary built with `-race` waits 1 s before exiting when it has failed.** In a test's repetition
  loop, count that second; it does not mean the test is slow.
- **A forbidden word can have more than one symbol:** `for {` catches the loop without a condition
  and `interface{}` catches the old alias of `any`. The search requires the exact text on the same
  line.
- **`float64` arithmetic in a test uses values where the equivalent calculations tie.** Adding
  `a/3 + b/3 + c/3` is a right answer that failed on `AverageOfThree(1, 2, 2)`.
- **A deadlock with a thousand goroutines goes past the output cap.** The runtime writes everyone's
  stack (940 KB in `saque`), and the app said the program "printed too much".
  `TestOutput.withoutFloodedStack` recognizes the `fatal error` at the start of stderr. The marked
  line comes from the goroutine stopped on a `Lock` inside a method called by another; if it ended up
  past the cut, the first one counts.
- **A construct asked for in the instructions, which does not change the result, goes in
  `required`.** Channel, mutex, goroutine and the call to `TurnOn` could be swapped for something
  else that gave the same answer. `race` catches the shared total; what is correct in another way
  (`atomic`, `sync.Map`) only the source text shows. "Without creating another slice" is measured
  with `testing.AllocsPerRun` and a large slice: a small one stays on the stack and counts zero.
- **"Does not split the array" is tested at every position.** `remover` only checked the last index,
  and `names[1:]` on the first passed. The test changes the whole returned slice after removing each
  one.
- **A deadlock is a `fatal error`, not a `panic`.** The grader stores both as a panic
  (`RunOutcome.Panic.fatal` says which), so `should_panic` and `"panics": true` cover the deadlock.

## Interface

- **`VSplitView` shifts the first half when the second changes type.** In the Playground, the output
  alternated between empty state, progress and result directly as a child of the split; after loading
  an example and running it, the editor moved down and left an empty band on top. Each half has a
  fixed container around it; today that is in `CodeUI`'s `SingleFilePlayground`, which the Go and
  Shell Playgrounds use, and in `ExerciseView`.
- **Text with backticks in `Text(String)` shows up with the backticks.** Empty states and
  introductions that cite `go test` go through `LocalizedStringKey`.

## Two languages

- **The course exists twice, with the same ids** (`Resources/go/en` and `Resources/go/pt`). One
  extra chapter, code block, title, test, hint or prediction option on only one side breaks
  `Tests/GoCoreTests/LanguageTests.swift`. If you change one, change the other in the same commit.
- **The names in the code are in English in both languages**: functions, types and tests. Comments
  and what the programs print are translated. So a block's `erro:` fragment and a prediction's
  `expect.error` can change between languages, and so can the expected output of a prediction that
  prints text. Parity only checks that the fragment exists, not its text.
- **The tests call `check(t, what, got, want)`**, and the app reads the `got:` and `want:` lines.
  `GoRunner` writes that function (`helper_test.go`). No exercise may declare `check` or `show`.
- **The learner's file has an English name** (`"file"` in `exercise.json`: `division_error` for
  `dividir`). Never with a `_test`, `_linux`, `_arm64` or similar suffix: Go reads those suffixes as
  a platform constraint and the file disappears from the build, with an error that does not point to
  the name.
- **Hints that cite a message** follow ``The compiler says `…` `` or ``go vet says `…` `` in
  English, and the test checks the quotation against the starter code's error, as in Portuguese.
- **The wrong answers are in `Tests/GoCoreTests/WrongAnswers/<language>/<id>/`, with the same file
  names on both sides**; the test checks the mirror.
- **Switching language switches the progress file** (`progresso.json` in Portuguese, the usual name;
  `progress-en.json` in English, in `~/Library/Application Support/LearnThings/go/`).
  `ProgressStore.switchFile` (CodeUI) first writes what was pending in the old file.
- **`-lang en|pt` applies only to that run**; the menu choice is stored in `appLanguage`.
- **Examples that depend on Portuguese words were adapted, not translated literally**: byte and rune
  counts use English words with accents (`née`, `résumé`, `café au lait`), money is `Cents`/`Dollars`
  with a decimal point, sizes are S/M/L/XL. When you touch one of these examples, redo the
  calculations the text cites in the language you touched.
- **`git add <paths>` does not isolate the commit**: what was already in the index (a `git mv`, for
  example) goes in too. Before committing a batch, check `git diff --cached --stat`. In the course's
  old repository, renames of READMEs and screenshots got into the chapters 1 to 6 commit that way.

## Testing in the VM

- **In a VM with no Homebrew and no administrator password at hand, Go comes in through the official
  tarball** in `~/sdk/go1.27.5`. `GoToolchain.candidates()` looks in `~/sdk/go1.*`, from newest to
  oldest.
- **The test does not demand what the instructions leave unsaid.** How many times a function is
  called, walking the iterator again and the exact text of a library error have to be in the
  instructions, or leave the test.

## Compiler messages

- **`do {` is a composite literal to the compiler.** The first complaint about a `do { x++ } while …`
  is about the `x++`, which is fine; `parseGo` removes it when there is a `while` after it. When
  choosing an explanation, see which error comes out first, not only whether it appears.

## Exercise tests

- **With two accounts, a single lock already protects both.** Releasing one of the mutexes right away
  only shows up with three accounts and 100,000 iterations: with 20,000, one test in ten passed.
- **Locking in the wrong order does not always deadlock.** The order is checked without luck: the
  test holds account 1, calls `Transfer(b, a, 1)` and sees with `TryLock` whether account 2 stayed
  free.
- **"Without storing" and "with an 8-byte bucket" can only be enforced by watching the reads.**
  `io.ReadAll` returned the right count. The test hands over a `Reader` that records the largest
  `len(p)`, and another measures `TotalAlloc` with a megabyte.
- **A constraint that lists only the types used in the tests compiles.** `int | float64 | string`
  passed in place of `cmp.Ordered`. The test uses a type that the instructions promise and do not
  name, and one made from `string`.
- **The first error in time and the first in the list are the same when only one task fails.** The
  test puts first a task that fails with another error when it is signaled.
- **A bit operation passes with `+` and `-` if each test touches a single bit.** Turn two on and off
  at once, with one of them already on.
- **A read failure is tested twice: with bytes and with none.** With the error only alongside the
  last bytes, stopping at `n == 0` and returning `nil` passed. An `io.MultiReader` with a reader that
  only fails at the end separates the two.
- **The text of an error that ends in `%w` is cut with `strings.Cut`.** Testing for `errors.As` needs
  an error with text after the `%w` and an `errors.New` with the same text.
