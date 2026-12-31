# Shell course gotchas

What cost time in the Shell course (some of it when it was still a separate app) and the rule that
keeps it from happening again. Read the root `gotchas.md` too, because screens, editor and progress
belong to `CodeUI` and to the app.

## bash and the tools

- **It is macOS's `/bin/bash` 3.2, and the tools are BSD** (`ShellToolchain.bash`). No
  `declare -A`, `mapfile`, `${var,,}`, `grep -P`, `\d`, `sed -i` without an argument, or `sort -h`
  with GNU in mind. When something changes in bash 4+ or in GNU, the text says so in one sentence,
  and the example runs on what the Mac has.
- **In the agent's shell, `grep` may be an alias for ugrep.** When trying out a command for the
  course, use `/usr/bin/grep`; otherwise the output and the messages do not match the app's.
- **bash 3.2's `printf` counts bytes for the width.** `%-10s` with `preço` comes out one column
  short, because `ç` takes two bytes. Chapter 1 (`ola-shell`) warns about it; in the exercises,
  table headers have no accents.
- **The environment is built from scratch** (`ShellToolchain.environment`).
  `PATH=/usr/bin:/bin:/usr/sbin:/sbin`, `LANG=en_US.UTF-8`, `TERM=dumb`, and `HOME` and `TMPDIR` =
  the run's folder. Nothing from Homebrew in the `PATH`: an example that works in Terminal may not
  work in the app.
- **BSD `tr` understands UTF-8 accents** with that `LANG`, so counting the words of the poem works;
  with `LANG=C` it would not.
- **The chapter text runs in English, and the learner's Terminal may be in Portuguese.** There,
  `printf '%.2f' 3.14` gives `invalid number`, `awk` reads `18.90` as 18 and `sort -n` gets the order
  of decimals wrong. The text recommends `LC_NUMERIC=C` or `LC_ALL=C`; prove it with
  `LC_ALL=pt_BR.UTF-8`.
- **BSD behavior that memory gets wrong.** `find -size -1M` is less than 1 MiB (it is GNU `find` that
  rounds up to the unit and finds only the empty ones), `-mtime +30` wants 31 full days, `seq 1 0`
  counts backwards, `head -n 0` is an error, `grep -r` without a folder searches the current one,
  bash's `[a-z]` glob catches uppercase letters, and `xargs` stops at an apostrophe. Run before you
  write.

## Grader and examples

- **The script sits at the root of the run's folder** (`$TMPDIR/LearnThings/shell/<uuid>`), next to
  the data files. `ls` and `*` see the script itself (`exemplo.sh`, `example.sh` or the exercise's
  file). Glob examples and exercises create a subfolder with hidden lines (`#| `) or with the test's
  `files`.
- **Examples get all of the language's data files; exercises, only those in `data`.**
- **A `bash` example passes only with exit code 0 and empty stderr.** Those that write to stderr on
  purpose are `bash,erro:fragment`; those that end with another code, `bash,falha`. The `set -x`
  trace goes to stderr and is not an error: `bash,rastro:fragment`, without the note "This example
  writes an error on purpose."
- **A hidden line (`#| `) only works when the surrounding text already says what it prepares.** An
  `echo *.jpg` whose folder nobody described shows names the reader does not know the origin of:
  leave the `mkdir` and the `touch` in view.
- **`bash -n` before running.** A syntax error becomes a diagnostic with a line, and the script does
  not run. bash repeats the line of code after the message (`` `code' ``); the parser
  (`Sources/ShellCore/Diagnostic.swift`) throws that line away.
- **Processes in their own session.** `ProcessRunner`, today in `CodeCore` and used by the three
  programming courses, uses `posix_spawn` with `POSIX_SPAWN_SETSID` and kills the whole session when
  it ends: a learner's `sleep 100 &` does not stay alive. Killing only the group is not enough: with
  `set -m`, bash gives each background command its own group, and its loop survived the run.
  `posix_spawn_file_actions_addchdir_np` is obsolete on macOS 26; use the one without `_np`.
- **An exercise that filters by a name also tests a piece of it** (`Nor`, `este`), with empty output.
  With only whole names, `$2 ~ /$1/` passed in `regiao-por-argumento`.
- **A lookup by key also tests a key that is the start of another** (`port` and `port_tls`). Without
  it, forgetting the ` = ` after the key passed in `muda-valor`.
- **In a test that ends with 0 and expects no error, a complaint from bash fails it.**
  `(( 08 >= 70 ))` gives `value too great for base`, and the `else` got the output right by chance.
  Only what bash reports with the script's line counts (`Diagnostic.parseBash`); what a program writes
  to stderr does not fail the learner, only the reference solution (`solutionPasses`). On screen, it
  is the `TestResult`'s `message`, not its `failure`, which says "The app could not run this test."
- **A count in `uniq -c` format does not demand the alignment.** With `"ignoresIndent": true` in
  `exercise.json`, the spaces at the start of lines do not count, and the instructions say so.
- **A "Use `head` and `tail`" in the instructions is a `required`.** Without it, `sed -n` passed. Both
  words carry the same reason, like the forbidden ones of the same exercise.
- **A reference solution that touches files must not lose data.** Renaming checks `[ -f ]` on the
  source and `[ -e ]` on the destination (an `mv` to a folder puts the file inside it; `mv -n` skips
  silently and exits with 0) and only announces the change inside `if mv ...; then`. To make `mv`
  fail in a test, which only creates files with content, use a 251-byte name and a longer new
  extension: it goes past APFS's 255 and gives `File name too long`.
- **A number typed by the learner with a leading zero is octal in `(( ))`.** Validate the digits and
  read it with `10#$n`.
- **The learner's text inside a `sed` `s` needs escaping.** In the replacement, `\`, `&` and the
  delimiter; in the pattern, `[ ] \ . * ^ $`. To avoid repeating the key in the replacement, give it
  back with `\(...\)` and `\1`. Do not escape `|` in the pattern for `grep`: on macOS's, `\|` is
  alternation.
- **The position of the right answer in predictions varies** (`answerPositionsVary`). To reorder,
  change the order of the options in both languages and keep the `id`s: progress stores the `id`, and
  parity compares the order.
- **A "no loop" `refactor` forbids `while` and `until`.** With only `while` on the list,
  `until ! read` passed. The instructions name everything that is forbidden.
- **"Without running any program" is checked with the PATH.** A list of forbidden names forgets `perl`
  and `rev`. With `"builtinsOnly": true` in `exercise.json`, the tests run with the PATH set to an
  empty folder (`/var/empty`). A truly empty PATH would search the current folder.
- **`set -euo pipefail` has many spellings.** The rule is a `pattern` that asks for the three options,
  together or across several `set`s; `strictModeCountsInAnySpelling` has the accepted and the
  rejected ones.
- **A test file whose name ends in `/` is an empty folder**, in `files` and in `filesAfter`; the
  content is only what the screen shows. `find -name '*.tmp' -delete` only deletes an empty folder,
  and the test with a file inside it did not see the defect.
- **Pipeline stages** come from the block's last top-level command (`PipelineTrace`, in
  `Pipeline.swift`). The test checks that the last stage gives the same output as the whole block;
  the button only appears when the stages of the code that runs match those of the code shown.
- **`-view stages` opens the chapter's pipeline with the most stages, not the first one**, and scrolls
  to the block, not only to the section title. The block may be well below the title (`argumentos`,
  `robustez`): scrolling only to the title, the stages opened outside the window and the screenshot
  came out without them. The title takes the reading to the section right away; when the stages
  arrive, `stagesJump` scrolls to the block, which on the page has the example itself as its id. A
  `-view` that opens something in the middle of the page scrolls to that thing, and the screenshot
  confirms that it appears.
- **The cheat sheet at the end of a chapter is a `cola` block, not `text`** (`CheatSheet`, in
  `LearnCore`). Two or more spaces separate the parts, and the last one is the explanation: with a
  single space, the explanation sticks to the command. Two commands on the same line are also
  separated by two spaces, with no "and", comma or slash, because each one is copied on its own. The
  test demands an explanation on every line and the same number of commands in both languages.
- **The `Highlighter` runs on every keystroke, with the text half typed.** A `\` at the end of a word
  went past the end of the text and crashed the app. Every two-character advance uses
  `min(u.count, …)`; `halfTypedTextStaysInsideTheText` paints every prefix of a script.
- **The name the learner searches for also has to appear where it does not count.** `grep "$1"` on a
  file passes if no similar value is in another field, on another line or in the middle of another
  word. Put in the test one that starts the same, one that is in the wrong field and one with a dot,
  which as a regex matches its neighbor.

## The macOS tools behind the figures

- **macOS's libc gets a basic match wrong.** In `baabca`, `a[^a]*[a-z]a*` should match `aa` at the
  first `a`, and `grep` and `sed` take `abca`; `awk` gets it right. The expression engine test
  (`anyPatternMatchesLikeSed`) breaks the tie with it, and accepts few such cases.
- **`N` on the last line of macOS's `sed` loses the line**: it ends without printing, as POSIX says.
  GNU's prints it. And macOS's `=` does not accept a range.
- **`sort` in `en_US.UTF-8` puts the hyphen before the comma**, the opposite of ASCII. `lapis,` and
  `lapis-` swap order in a key that runs to the end of the line.
- **`xargs -I {}` does not preserve the line.** macOS's splits the line into words and joins them
  again with a single space; quotes and backslashes still apply. A line of only spaces becomes one
  empty argument.
- **macOS's `xargs` passes at most 5,000 arguments at a time.** It is that, not `ARG_MAX`, that
  decides how many calls come out of a list of short names.
- **A test that compares the engine with the tool runs the cases in batches of 100** (`answers`, in
  `ToolFigureTests.swift`): a script with hundreds of commands goes past the runner's 5 seconds.
- **A figure caption must not repeat an exercise hint.** The search index rejects texts that give
  away the answer, and the failure shows up in `SearchTests`, far from the figure.
- **Only a figure that a chapter cites gets photographed.** Zero screenshots with the right id means
  the fence is not in the text yet.
- **`[A-Z]` does not mean the same thing in bash and in grep.** In globs, bash 3.2 in `en_US.UTF-8`
  follows the locale's order, `aAbB…zZ`: `[A-Z]` catches `b` and leaves `a` out, and `é` comes right
  after `e`. `grep`, `sed` and `=~` match by the character code, but accept or reject the range by the
  locale's order: `[a-C]` is valid and matches nothing, `[C-a]` is an error. The order is in
  `GlobPattern`, and `rangesFollowTheOrderOfBash` checks it against `/bin/bash`.

## Two languages

- **The course exists twice, with the same ids** (`Resources/shell/en` and
  `Resources/shell/pt`). One extra chapter, block, tag, title, test, hint or option on only one side
  breaks `Tests/ShellCoreTests/LanguageTests.swift`. If you change one, change the other in the same
  commit.
- **The sample data changes name and content** (`vendas.csv`/`sales.csv`,
  `poema.txt`/`poem.txt`, in `Resources/shell/<language>/data`). Parity only counts how many there
  are; whoever touches one has to redo the calculations the text cites in the other.
- **The learner's file has an English name in the English course** (`"file"` in `exercise.json`), and
  the examples run as `example.sh`: that is the name that appears in bash's messages.
- **The wrong answers are in `Tests/ShellCoreTests/WrongAnswers/<language>/<id>/`, with the same
  file names on both sides.**
- **Switching language switches the progress file** (`progresso.json`, `progress-en.json`, in
  `~/Library/Application Support/LearnThings/shell/`).
- **The Playground examples are in `Resources/shell/<language>/playground`**, with the same file
  names in both languages. The order in `index.json` is the order in the inspector, and the first is
  the code the Playground opens with. Titles cannot repeat (the inspector uses them as identity);
  `PlaygroundSampleFiles` (in `PlaygroundSamplesTests.swift`) checks.
- **The bash error glossary** has its text in `glossary.json` and its patterns, in order, in
  `Sources/ShellCore/ErrorGlossary.swift`. A new entry: the pattern in Swift and the id in both JSON
  files.
- **Stages are only for the last pipeline.** What comes before it in the block runs (variables,
  functions, `cd`), but with its output discarded by `exec`; without that, in a block with two
  pipelines, the first one's output appeared at the top of every stage of the second. A `{ }` around
  it would work, but `exec` on the same line keeps the error line numbers.
- **A `\r` in bash's text becomes `^M` before becoming a diagnostic** (`showingCarriageReturns`, in
  `Sources/ShellCore/Diagnostic.swift`). Written as it came, it does not show, and the message cites a
  command that looks right. The search is by scalar: in Swift, `\r\n` is a single `Character`, and
  looking for `"\r"` in the text finds nothing.
- **A file missing at the end of the test has two stories**: the script deleted it, or never created
  it (`Mismatch.missing(existed:)`); and so does an extra one (`.leftover(existed:)`). A single
  sentence for both accused of "not created" a file that the test itself had put in the folder.

## The bash that the figures and examples show

- **The app runs `bash -n` before the script**, and it reads the whole file without executing
  anything: an `extglob` pattern (`!(*.txt)`) is a syntax error even with `shopt -s extglob` on the
  line above. Those examples go in `console` blocks.
- **`.*` matches `.` and `..` in bash 3.2 and does not in zsh.** An example with hidden files uses
  `.[!.]*`.
- **`[ -n $v ]` without quotes, with `v` empty, succeeds**: only one argument is left, `-n`, and a
  non-empty text is true. It is the error the `test-arguments` figure shows.
- **`shift 2` with only one argument fails and consumes none.** In a `while [ $# -gt 0 ]`, that is an
  endless loop, and the test ends at the time limit.
- **A signal during a foreground command waits for the command only if there is a `trap` for it.**
  With only `trap … EXIT`, bash exits right away with 143 and leaves the `sleep` orphaned. Measure
  before you write.
- **A figure model that passes `&state` to a closure that also changes `state` crashes the app**
  ("Fatal access conflict detected"). The closure takes `() -> Void` and changes the captured
  variable.
- **`.disabled` washes out the colors of the answer on a `.plain` button.** After the guess, use
  `.allowsHitTesting(false)`.
- **The `leavesNothing` option of `exercise.json`** fails a script that leaves in the folder a file
  the test does not expect. It is what enforces cleaning up the temporary file in
  `grava-sem-estragar`.
- **A figure field does not silently filter out what it cannot draw.** The learner types `{a,b}` or
  `[0-9]`, the character vanishes, and the figure answers about a different text. Let it through and
  show a warning; the test draws random patterns and compares with bash, zsh and `/usr/bin/grep`.
- **The `grep` on your command line may be another program** (an alias for ugrep, for example). To
  check what the course says, call `/usr/bin/grep`.
- **In bash 3.2, `${nome^^}` does not stop the script.** It gives `bad substitution`, drops the
  command along with the surrounding loop or function and carries on at the line below; only `set -e`
  stops it.
- **The Playground is not a sandbox.** The folder and `HOME` are temporary, but `/Users/…` and `..`
  reach the real files. Do not promise otherwise in any text.
- **A figure that is too wide cuts off the whole page, not just itself.** `FigureCard` shrinks the
  font until the drawing fits; at the normal size it has to fit in 382 pt, in every choice
  (`NarrowCardTests`).
- **The test only demands the exit code the instructions state.** The `status` in `tests.json` accepts
  a number, `"nonzero"` (the instructions only ask the script to report failure) and `"any"` (the
  instructions do not mention the code: finding nothing is 0 in `awk` and 1 in `grep`). A test with no
  output at all and no `status` demands 0. It applies to all of the exercise's tests, including those
  that do find something: a `while … [ … ] && printf` ends with the code of the last line read, and
  the correct result was marked as failed.
- **A `TextField` with a computed `Binding` calls `set` when it gains focus, with the text that was
  already there.** Whoever marks "yours" in `set` has to compare with the current text first.
- **A sample text only demands the letters it has.** No domain had a hyphen or a digit, and the
  expression that forgot them passed. For each class in the instructions, one address that needs it
  and one that must not have it.
