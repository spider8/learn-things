<h1 align="center">Learn Shell</h1>

<p align="center"><em>shell scripting with the bash that comes with your Mac</em></p>

<p align="center"><strong>English</strong> · <a href="README.pt-BR.md">Português</a></p>

<p align="center">
A macOS course in shell scripting: short chapters whose examples run where you read them,<br>
guides to grep, sed, awk and the other text tools, and exercises whose tests run your script<br>
with <code>/bin/bash</code> 3.2 and the BSD tools in <code>/usr/bin</code>, the ones every Mac already has.
</p>

<p align="center">
  <img src="https://img.shields.io/badge/macOS-26%2B-black?logo=apple" alt="macOS 26+">
  <img src="https://img.shields.io/badge/Swift-6.2-F05138?logo=swift&logoColor=white" alt="Swift 6.2">
  <img src="https://img.shields.io/badge/SwiftUI-Liquid%20Glass-0A84FF" alt="SwiftUI">
  <img src="https://img.shields.io/badge/bash-3.2-4EAA25?logo=gnubash&logoColor=white" alt="bash 3.2">
</p>

Part of [Learn Things](../../../README.md), ten hands-on courses in one macOS app.

![The Arrays chapter: a runnable example with its Run button, the chapter list in the sidebar and the chapter's sections and exercises in the panel](../../screenshots/shell.png)

## What's inside

- **11 chapters** on the language, from *Hello, shell* to *Robust scripts*, by way of variables and quoting, script arguments, conditionals, loops, functions, expansions, redirection and pipes, processes, signals and jobs, and arrays.
- **9 deep guides**, one per family of text tools: `grep`, regular expressions, `cut`/`paste`/`join`, `sort`/`uniq`, `tr`/`wc`/`head`/`tail`, `sed`, `awk`, `find`/`xargs`, and *Recipes*, twelve real tasks on the course files, each one a pipeline. Every guide ends with a cheat sheet.
- **311 examples that run on the page**, 35 of them written to fail or to print an error, because that is what the paragraph is about. When a block ends in a pipeline, **Stages** shows what comes out after each command.
- **47 figures** that you play step by step or type into, in every chapter and in every guide but *Recipes*: how a line is cut into arguments, what `fork` copies, a pipe that fills up, `sed` and `awk` going through a file line by line.
- **97 exercises**, four to seven per chapter and guide, of four kinds: 37 **Write**, 23 **Fix it**, 28 **Predict** and 9 **Refactor**. The 69 you write have 379 tests between them, each running your script with its own arguments, standard input and files.
- **7 sample files** per language (a web server log, an app log, grades, a poem, a sales CSV, a config file and a `passwd`-style user list), the same data in chapters, exercises and the Playground.
- **26 error explanations** for the messages bash and the BSD tools print most: `command not found`, `unbound variable`, `bad substitution`, a bash 4 feature on bash 3.2, Windows line endings, `sed` and `awk` syntax errors and the rest. Each one shows up under the original message.
- **Playground:** a script of your own, with arguments, standard input and the sample files, and ShellCheck's warnings when it is installed.

## Chapters and guides

A chapter is a narrow column of text with code blocks in it. A block with **Run** goes to bash in a new temporary folder that holds the course's sample files, and the output, the error output and the exit status appear below it. **Open in Playground** copies the block to the Playground. The panel on the right lists the chapter's sections and its exercises.

![The Recipes guide with Stages open on its first pipeline, which finds the five busiest IPs in access.log: what comes out after each command, from cut to head -5](../../screenshots/courses/shell/guide.png)

**Stages** runs the last pipeline of the block one prefix at a time: the first command alone, then the first two, and so on, so you see the data change shape at each `|`. The button appears only when the stages of the code that runs match the code on the page.

The guides are written for the tools as macOS has them. Where the BSD version differs from the GNU one most tutorials assume, the guide says so and shows what works on the Mac: `sed -i ''` and the error the GNU form gives, `a\` with the text on the next line, no `head -n -2`, `\d` that `grep` accepts and `sed` reads as a plain `d`, `awk` counting bytes where gawk counts letters. The chapters do the same for bash 4 features that 3.2 lacks, such as `declare -A`, `mapfile` and `${name,,}`.

## Exercises

Each exercise is a `.sh` file. **Run Tests** (⌘↩) checks the syntax with `bash -n` first; a syntax error stops there, at the line bash complained about, and no test runs. Then each test runs the script in its own temporary folder, with its own arguments, standard input and files, all tests at once, each with a 3-second limit, so an endless loop in one test doesn't hold up the others. A test can check what the script prints, a piece of what it writes to standard error, its exit status, the files it leaves behind and the ones it should have deleted. A failed test shows what was wanted and what came out.

![The Fix it exercise The final exam ranking, run with its starter script: a failed test with the wanted and the actual output side by side](../../screenshots/courses/shell/exercise.png)

Hints open one at a time. **Show Solution** asks first, then shows the reference script, which you can compare with yours or load into the editor. **Explain**, next to a failed test or a syntax error, asks the Mac's on-device model to explain it in plain words.

| | Chapter | Exercises |
|---|---|---|
| 1 | Hello, shell | Hello, shell *(write)* · Price table *(write)* · Fail properly *(fix it)* · What comes out? *(predict)* · Four statuses *(predict)* |
| 2 | Variables and quoting | Echo the line *(write)* · Order total *(fix it)* · Grade average *(write)* · Where the name ends *(predict)* · What the child sees *(predict)* |
| 3 | Script arguments | Greet everyone *(write)* · Backup copy *(fix it)* · Titled list *(write)* · How many arguments? *(predict)* |
| 4 | Conditionals | File or folder? *(fix it)* · Yes or no *(write)* · Student status *(write)* · Text, number or pattern *(predict)* |
| 5 | Loops | User names *(fix it)* · Configuration value *(write)* · Count without a loop *(refactor)* · What is n? *(predict)* · The loop that stops at the first *(fix it)* · A head with options *(write)* |
| 6 | Functions | Each user's shell *(write)* · The times table that stops early *(fix it)* · The message that got into the total *(fix it)* · The counter that does not count *(predict)* · Whose variable is it *(predict)* |
| 7 | Expansions | One file, three cuts *(predict)* · Change the extension *(write)* · Numbered photos *(fix it)* · Just the name *(refactor)* · Each in its own phase *(predict)* · Hidden files *(write)* |
| 8 | Redirection and pipes | The order of redirections *(predict)* · Make the config file *(write)* · The complaints that escaped the log *(fix it)* · Without the cat *(refactor)* · The status of each part *(predict)* |
| 9 | Processes, signals and jobs | Inside and outside *(predict)* · The status of the one who was killed *(predict)* · Check in parallel *(write)* · The Ctrl-C that does not stop *(fix it)* |
| 10 | Arrays | How many items? *(predict)* · Backwards *(write)* · A column by name *(write)* · The list that fell apart *(fix it)* |
| 11 | Robust scripts | Where set -e stops *(predict)* · The region that brings the script down *(fix it)* · Works on Linux, breaks on the Mac *(fix it)* · Column sum *(write)* · A TERM halfway through *(predict)* · Sort without losing the file *(fix it)* · One at a time *(write)* |
| Guide 1 | grep: finding lines | Hits from one IP *(write)* · Any ERROR in the log? *(fix it)* · Before the crash *(write)* · Without wc *(refactor)* · Zero, but with which status? *(predict)* |
| Guide 2 | Regular expressions | Dates in the text *(write)* · Emails in the text *(write)* · IPs in the text *(fix it)* · Up to which quote? *(predict)* · The star matches nothing *(predict)* |
| Guide 3 | cut, paste and columns | Three spaces *(predict)* · Logins on one line *(write)* · The file extension *(fix it)* · Average with a name *(write)* |
| Guide 4 | sort and uniq: sorting and counting | Without uniq *(refactor)* · The most requested pages *(write)* · The final exam ranking *(fix it)* · Only in one region *(write)* · uniq without sort *(predict)* |
| Guide 5 | tr, wc, head and tail | How many lines? *(predict)* · How many records? *(fix it)* · Lines in the middle *(write)* · The range past the end *(predict)* · Lowercase without cat *(refactor)* |
| Guide 6 | sed: editing the stream | p without -n *(predict)* · Change a config value *(write)* · Dates in US format *(write)* · The database block, without a loop *(refactor)* |
| Guide 7 | awk: columns and sums | Changing a field *(predict)* · Actions per user *(write)* · The region from the argument *(fix it)* · The total without a loop *(refactor)* |
| Guide 8 | find and xargs: files in bulk | xargs two at a time *(predict)* · Delete the temp files *(fix it)* · Files per extension *(write)* · Without counting the trash *(write)* · From .jpeg to .jpg *(write)* |
| Guide 9 | Recipes | Report by product *(write)* · The wrong report *(fix it)* · Each user's slowest request *(write)* · From log to CSV, without a loop *(refactor)* · Logins per shell *(write)* |

In a **Predict** exercise the script is read-only and you pick one of four answers. **Answer** shows whether you got it right, why, and what bash did when it ran the script for real. Predictions come back in the daily review, answered right there with keys 1 to 4.

![The Predict exercise The order of redirections, answered wrong: the right answer, the explanation and what bash printed](../../screenshots/courses/shell/predict.png)

In a **Refactor** exercise the script already works and has to keep working without a given word, such as `cat`, `wc`, `uniq` or a `while` loop. The word counts only outside comments, quoted strings and here documents; when it is there, the script doesn't run, and each line that uses it is listed with the reason and a button that jumps to it.

![The Refactor exercise Without wc, rejected: the line that still uses wc and why grep -c is enough](../../screenshots/courses/shell/refactor.png)

## Playground

![The Playground running the Hello, world sample, with its output below the editor and the panel listing the samples and the files in the folder](../../screenshots/courses/shell/playground.png)

The Playground runs one script with the arguments and the standard input you type. It runs in a new temporary folder with the sample files, which is also `HOME`, and the folder is deleted at the end: an `rm` on a plain name or on `~/…` stays inside it. **The folder is not a fence:** the script runs with your permissions, and a full path (`/Users/…`) or a `..` reaches your real files. `bash -n` checks the syntax first, and the script is stopped after 5 seconds. Six samples are a click away in the panel, from *Hello, world* to *The unquoted variable*. Script, input and arguments are saved between launches.

ShellCheck is optional. The app looks for it in `/opt/homebrew/bin`, `/usr/local/bin` and `/opt/local/bin`, since an app opened from the Finder doesn't inherit the Terminal's `PATH`; when it finds it, its warnings appear next to the lines they point at, with a link to the ShellCheck wiki. Without it, the course works the same, the Playground shows only bash's own errors, and the Overview says ShellCheck wasn't found and how to install it (`brew install shellcheck`). Exercises never use it.

Every script, in the Playground, the examples and the tests, gets an environment built from scratch: `PATH=/usr/bin:/bin:/usr/sbin:/sbin`, `LANG=en_US.UTF-8` and the run folder as `HOME` and `TMPDIR`. Nothing from Homebrew is on the `PATH`, so a script that leans on GNU tools in your Terminal may behave differently here, as it would on another Mac.

## How it's checked

The Learn Things test suite checks, in English and in Portuguese, that:

- the reference solution of each of the 69 exercises with tests passes them all, and prints nothing on standard error where the test expects nothing there;
- each starter script fails: a **Fix it** may not even parse, and then its first error has an explanation; a **Refactor** is rejected for its forbidden word and passes the tests when that check is off;
- 325 plausible wrong answers per language, spread over all 69 exercises, fail at least one test or are rejected, with the same file names in both languages;
- the right answer to each of the 28 predictions is what bash prints for that script, and the right answer's position varies;
- each of the 311 chapter examples does what its opening line says (exit status 0 and nothing on standard error, a failure, or the quoted error), and the last stage of every pipeline prints the same as the whole block;
- the figures agree with the tools on the Mac: the same lines and patterns go through the figure and through the system's bash, `grep`, `sort`, `sed`, `awk`, `find` and `xargs`;
- a syntax error stops the run with the right line, runtime errors point at their line, and a script that never ends is stopped with its whole process group;
- both languages have the same chapters, sections, examples, exercises, tests, hints and error explanations, with English file names in the English course and no words left over from the other language.

The checks on parity and leftovers are shared with Rust and Go, and the process limits with every programming course. The rest is Shell's own:

```bash
swift test --filter ShellCoreTests
```

## How it's built

Shell shares its screens with Rust and Go: the chapter reader, the exercise editor and test panel, the Playground and the course model live in [`CodeUI`](../../../Sources/CodeUI), and the process runner, which runs each script in its own process group with a time and output limit, in [`CodeCore`](../../../Sources/CodeCore). What is bash's own lives in [`ShellCore`](../../../Sources/ShellCore): the toolchain and its environment, the runner for examples, tests and stages, the pipeline splitter, the parser for bash and ShellCheck messages, the error glossary and the highlighter. [`ShellUI`](../../../Sources/ShellUI) holds the course's texts, its Playground and the figures. The content is in [`Resources/shell`](../../../Resources/shell), one folder per language with the same ids, and the wrong answers in [`Tests/ShellCoreTests/WrongAnswers`](../../../Tests/ShellCoreTests/WrongAnswers).
