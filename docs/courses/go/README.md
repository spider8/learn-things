<h1 align="center">Learn Go</h1>

<p align="center"><em>Go with the compiler at your side</em></p>

<p align="center"><strong>English</strong> · <a href="README.pt-BR.md">Português</a></p>

<p align="center">
A Go course for macOS: short chapters whose examples run right on the page,<br>
and exercises graded by <code>go test</code>, with the Go installed on your Mac.<br>
From the first program to goroutines, mutexes and generics, with the compiler's errors explained.
</p>

<p align="center">
  <img src="https://img.shields.io/badge/macOS-26%2B-black?logo=apple" alt="macOS 26+">
  <img src="https://img.shields.io/badge/Swift-6.2-F05138?logo=swift&logoColor=white" alt="Swift 6.2">
  <img src="https://img.shields.io/badge/SwiftUI-Liquid%20Glass-0A84FF" alt="SwiftUI">
  <img src="https://img.shields.io/badge/Go-1.25%2B-00ADD8?logo=go&logoColor=white" alt="Go 1.25+">
</p>

Part of [Learn Things](../../../README.md), ten hands-on courses in one macOS app.

![The exercise Withdrawals without a negative balance, solved: a thousand goroutines withdraw from one balance and all three tests pass](../../screenshots/go.png)

## What's inside

- **21 chapters**, from *Hello, Go* to *What the runtime does for you*, by way of variables, formatting, conditionals, functions, loops, structs, interfaces, errors, slices, maps, pointers, packages, reading and writing, goroutines and channels, mutexes, concurrency patterns, generics, iterators and enums.
- **249 examples that run on the page**: 198 that compile and run, 31 that fail to compile on purpose, 16 that end in a panic or a deadlock, 2 that `go vet` complains about and 2 where the race detector finds a race.
- **56 figures** that you play step by step, drag or type into, at least one in every chapter, and 5 still drawings of the stack and the heap.
- **115 exercises** of four kinds: 62 **Implement**, 19 **Make it compile**, 31 **Predict** and 3 **Refactor**. The 84 that you write code for carry 317 tests between them.
- **108 explained errors**: the messages you meet most often from the compiler, `go vet` and the runtime come with a short explanation next to the original text.
- **Playground**: a `main.go` of your own, with 5 sample programs to start from.
- **English and Brazilian Portuguese**, with the same ids in both. The English side translates the code as well: function names, test names, comments and what the programs print.

Nothing is downloaded while you study. The app calls the `go` on your Mac with `GOTOOLCHAIN=local` and `GOPROXY=off`, so there is no toolchain switch and no module fetch.

## Chapters

Each chapter is a reading with code blocks. A Go block has **Run**: `go` compiles and runs it, and the output appears below, with the compile and run times. A block that is meant to fail has **Compile** and shows the error, which is what the paragraph is about, pointing at the line inside the block. Blocks don't need `package` or `import`: the app writes the header on the same line as the code, so the line numbers in errors match the ones you see, and adds the imports the code uses. **Open in Playground** copies any block into the Playground as a complete, formatted program.

![The Pointers chapter: an example with & and *, and a figure that runs it line by line, stopped where *p = 20 writes to x through the arrow](../../screenshots/courses/go/memory-diagram.png)

The figures show what the text explains while it happens: press `append` until the array moves, assign to an interface and watch its two halves, follow a panic down the stack, send into a full channel and see who waits, order two increments until one is lost, close the circle of a deadlock, cancel a context. The chapters on functions, slices and pointers also have still drawings of memory: each function's frame on the stack, pointers as arrows and slices as windows over the same array.

## Exercises

Each exercise is a `.go` file with a prompt, hints that open one at a time and the chapter it belongs to. **Run Tests** (⌘↩) compiles your file together with its tests (`go test -c`, which runs `go vet` first) and then runs each test in its own process, with a 3-second limit: an endless loop or an `os.Exit` only fails the test it happened in. ⌘[ and ⌘] move to the previous and next page, chapters included.

![Make it compile: the exercise Almost a Shape, with the compiler's have and want lines and the explanation of a type that doesn't satisfy an interface](../../screenshots/courses/go/make-it-compile.png)

In a **Make it compile**, the file starts out broken. The tests don't run until it compiles, and the panel lists the errors in order, each with **Go to Line** and, when the message is a known one, an explanation of what it means. When only `go vet` complained, the panel says the code compiles and that the tests wait for vet.

![Implement: the exercise Reading a port with the starter code, six tests failing, and the want and got of the first one](../../screenshots/courses/go/failing-tests.png)

In an **Implement**, you write the functions until every test passes. A failed test shows what it checked, the value it wanted and the one it got; a panic shows the line in your file; what your code printed is kept with the test. **Explain** next to an error or a failed test asks the Mac's on-device model for a plain explanation. Ten exercises, in the chapters on goroutines, mutexes and concurrency patterns, build with the race detector (`-race`), which points at the line where two goroutines touch the same data without a lock.

![Predict: the exercise Two appends, one array, answered wrong, with the right answer, the explanation and what Go printed](../../screenshots/courses/go/predict.png)

In a **Predict**, the program is read-only and you choose what Go will do with it: print something, refuse to compile or panic. After **Answer** (⌘↩), the app marks your choice and the right one, explains why, and then compiles and runs the program for real, so the output, the error or the panic sits next to the explanation.

In a **Refactor**, the code already passes its tests and has to keep passing without a given word: `else` in *Shipping without else*, `break` in *The condition in the right place*, `switch` and `any` in *Each shape takes care of its own area*. The inspector lists the words under **Without**, and an answer that uses one (outside comments and strings) is rejected before compiling, with the line.

**Show Solution** opens the reference solution in a sheet, after a confirmation while the exercise is unsolved; **Load in Editor** puts it in place of your code. Once every test passes, **See the Solution** opens the same sheet, to check it against what you wrote.

| # | Chapter | Exercises |
| --- | --- | --- |
| 1 | Hello, Go | Hello, name · A forgotten calculation · One import too many · The brace that fell to the next line |
| 2 | Variables, types and constants | Variables without a value · Declaring twice · Average of three grades · A stadium too small · Past the limit |
| 3 | Formatting and text | Price tag · Swapped verbs · How many characters are in café? · Counting letters, not bytes |
| 4 | Conditionals | A number as a condition · From score to letter grade · A variable that ends too soon · The deposit that vanished · Falling into the case below · Shipping without else |
| 5 | Functions | Quotient, remainder and ok · Digit sum · Two values, one variable · Three meals · After the return · One function after the other · A total that remembers |
| 6 | Loops | Positions that skip · The position nobody uses · Back to front · The condition in the right place · Deferred inside the loop |
| 7 | Structs | Meetings that overlap · Has a Person, is not a Person · The copied score · Same fields, different order · The envelope |
| 8 | Interfaces | Almost a Shape · The rectangle that grew later · Dollars on the screen · Anything becomes text · A price that looked like a decimal · Each shape takes care of its own area |
| 9 | Errors | A division that can fail · The error thrown away · One value short in the return · Reading a port · Which field was missing? · A wrapped error isn't equal · From panic to error · The right password that fails |
| 10 | Arrays and slices | The largest in the list · Two appends, one array · Only the even ones · The append that got lost · The podium and fourth place · Reverse in place · Out of the middle |
| 11 | Maps | Counting words · A key that doesn't compare · Zero or missing · The map that was never created · The ones that show up again · Grouping by initial · The inner map |
| 12 | Pointers | Swapping two values · The birthday that didn't stick · Who has the method · A counter that counts · A user who may be missing · The pointer stayed behind |
| 13 | Packages and modules | Lowercase doesn't leave the package · Who runs first · The early variable · A title becomes an address · Leap year · Cases that catch |
| 14 | Reading and writing | The whole bucket · How many bytes? · Lines with something in them · Almost a Writer · The book's card |
| 15 | Goroutines and channels | Adding up in two halves · Nobody on the other end · One more than the capacity · The range that never ends · Two channels into one · With a deadline · The sum that comes out too early |
| 16 | Mutexes | A counter for many goroutines · Attendance list · The lock nobody released · Withdrawals without a negative balance · Transfers in both directions |
| 17 | Concurrency patterns | At most three at a time · The timer nobody turns off · A query you can walk away from · Who stops together · The first error stops them all |
| 18 | Generics | Filter any list · Comparing what can't be compared · Grouping by a key · Dollars is not float64 · A constraint of your own · A queue of anything |
| 19 | Iterators | Where yield comes from · Who prints first · Only the first ones |
| 20 | Enums | Days with names · What each constant is worth · A size from outside · Permissions in bits |
| 21 | What the runtime does for you | A circle with nobody outside · How many collections until the end · Just the header · Just one allocation |

## Playground

![The Playground with Hello, world run, and the list of sample programs in the inspector](../../screenshots/courses/go/playground.png)

The Playground is a single `main.go` for trying an idea, running a chapter example or provoking the compiler on purpose. **Run** (⌘↩) builds it with `go build`, as `go run` would, and runs `go vet` at the same time: what vet flags shows up as a warning, and the program runs anyway. Only the standard library is available, standard input is empty and the program is stopped after 5 seconds. The inspector has 5 samples (*Hello, world*, *Goroutines and a channel*, *The append that shares memory*, *Errors as values* and *A panic at run time*), and the code is saved between launches.

## Finding Go

The course looks for `go` in `$GOROOT/bin`, `/usr/local/go/bin`, `/opt/homebrew/bin`, `/usr/local/bin` and `~/sdk/go1.*/bin`, since an app opened from the Finder doesn't get the shell's `PATH`. Without it, the chapters can still be read, and the Overview shows how to install it, with **Copy the Command** (`brew install go`, when Homebrew is there), **Official Installer** and **Look Again**. A Go older than 1.25 counts as missing, because every module the app compiles declares `go 1.25`. The **Help** menu links to A Tour of Go, Effective Go, the language specification and the standard library documentation.

## How it's checked

The Learn Things test suite compiles every Go file in the course with the `go` it finds; without Go, those tests are skipped. In both languages, it checks that:

- each exercise's reference solution passes every test, and the starter code doesn't: an **Implement** compiles and fails, a **Make it compile** doesn't compile and its first error has an explanation, a **Refactor** uses the forbidden word;
- a hint that quotes the compiler or `go vet` quotes the message the starter code really gets;
- 199 plausible wrong answers per language, across 84 exercises, compile and then fail at least one test or are rejected for a forbidden word, with the same files in both languages;
- the right answer of each **Predict** is what Go does with the program (the same output, the same error or the same panic), and the right answer is not always in the same position;
- every chapter example does what its block says: runs, fails to compile with the quoted error, panics, gets a `go vet` warning or is caught by the race detector;
- what a figure shows is what the real `go` prints for the same program;
- errors in an example point at the line shown in the block, even after the app moved declarations out of `main`;
- compiler errors with continuation lines, `go vet` warnings, panics, deadlocks, `os.Exit`, endless programs and endless tests are all read correctly from `go`'s output;
- the error glossary picks the specific entry before the generic one, has the same entries in both languages, and each explanation added is provoked in the installed `go`;
- English and Portuguese have the same chapters, sections, examples, exercises, tests, hints and options, with no prose left over from the other language, and English file names that Go won't drop as platform-specific (`_test`, `_linux`, `_arm64`).

```bash
swift test --filter GoCoreTests
```

```bash
swift test --filter CodeCoursesTests
```

The second one covers the checks Go shares with the Rust and Shell courses. There are no scripts for this course in `tools/`.

## How it's built

Go, Rust and Shell share their screens and their model: chapters, exercises, the test panel and the Playground live in [`CodeUI`](../../../Sources/CodeUI) and [`CodeCore`](../../../Sources/CodeCore). What is Go's own:

- [`GoCore`](../../../Sources/GoCore): finding `go` and its version (`GoToolchain`), compiling and running exercises, examples and the Playground (`GoRunner`), reading the compiler's and vet's messages (`Diagnostic`), the error glossary (`ErrorGlossary`), turning chapter blocks into programs (`GoLanguage`) and syntax highlighting.
- [`GoUI`](../../../Sources/GoUI): the course's texts, install instructions and Playground settings, in `GoCourse.swift`, and the figures.
- [`Resources/go`](../../../Resources/go): `en/` and `pt/`, each with the chapters in Markdown, one folder per exercise (statement, starter code, solution and `main_test.go`), `glossary.json` and the Playground samples.
- [`Tests/GoCoreTests`](../../../Tests/GoCoreTests): the course's tests and the wrong answers, in `WrongAnswers/en` and `WrongAnswers/pt`.
