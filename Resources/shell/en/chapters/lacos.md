## for over a list

`for` runs the same block once for each word in a list, with the variable holding one word at a time. The block goes between `do` and `done`:

```bash
for fruit in apple banana "passion fruit"; do
  echo "I like $fruit."
done
```

The list follows the usual rules: the quotes keep `passion fruit` as a single word. The most common list in a script is the arguments, and there the right form is `"$@"`, quoted, for the reason shown in the chapter on arguments:

```bash
set -- grades.txt "summer trip.jpg" sales.csv
for file in "$@"; do
  echo "argument: $file"
done
```

`for file; do`, without the `in`, is a shortcut for the same `for file in "$@"; do`.

## for over a glob

A pattern like `*.jpg` in the list turns into the names of the files that match it, in alphabetical order. Each name reaches the variable whole, even with a space, because globbing happens after word splitting. In a folder with `beach.jpg`, `summer trip.jpg`, `hills.png` and `notes.txt`:

```bash
#| mkdir photos && cd photos && touch beach.jpg "summer trip.jpg" hills.png notes.txt
for photo in *.jpg; do
  echo "photo: $photo"
done
```

That is why the way to go through files is a glob, not `for f in $(ls)`: the output of `ls` is text, and it would go through word splitting, breaking `summer trip.jpg` in two.

When nothing matches, bash leaves the pattern as it is, and the loop runs once with `*.gif` itself in the variable. `shopt -s nullglob` changes that: a pattern with no matches becomes an empty list, and the loop does not run.

```bash
#| mkdir photos && cd photos && touch beach.jpg hills.png
for photo in *.gif; do
  echo "photo: $photo"
done
shopt -s nullglob
for photo in *.gif; do
  echo "photo: $photo"
done
echo "done"
```

## Counting: for (( )) and seq

To repeat something a number of times, bash has a C-style `for`, with the same arithmetic as `(( ))`: the starting value, the condition to keep going and the step. Another way is the list that `seq` prints: `seq 2 2 8` counts from 2 to 8, in steps of 2.

```bash
for (( i = 1; i <= 3; i++ )); do
  echo "round $i"
done
for n in $(seq 2 2 8); do
  printf '%s ' "$n"
done
echo
```

Leaving `$(seq ...)` unquoted is on purpose: word splitting is what separates the numbers. You will also see `{1..5}`, which bash expands to `1 2 3 4 5`; it only takes numbers written out, not variables. Be careful with `seq` when the limit can be zero: on macOS, `seq 1 0` counts backwards and prints `1` and `0`, while `for (( ))` makes no pass at all.

## while read: a file line by line

`while` runs its block as long as its command succeeds. With `read`, which fails when the input runs out, it reads a whole file, one line per pass. The file comes in with `<` after `done`, and the whole loop reads from it:

```bash
n=0
while IFS= read -r line; do
  n=$((n + 1))
  echo "$n: $line"
done < grades.txt
echo "$n lines"
```

`read` also fails when the last line does not end with a line break, and the loop silently drops it, even though it is already in the variable. Files written by programs almost always end with the line break, but files written by hand sometimes do not. If the file may come like that, accept the leftover too: `while IFS= read -r line || [ -n "$line" ]; do`.

The `<` applies to the whole loop, not just to `read`. Any command inside that reads standard input reads from the same file, starting where `read` stopped. `ssh` and `ffmpeg` do that, and here a `cat` stands in for them:

```bash
while IFS= read -r line; do
  echo "read: $line"
  cat > /dev/null
done < grades.txt
```

The loop made a single pass, with no error at all. `cat` took the rest of the file, and the next `read` found the end. The fix is to give the command an input of its own, an empty one: `ssh "$machine" uptime < /dev/null`.

```figure read-loop-cursor
The loop and the commands inside it share one cursor. See where it stops in each case.
```

With more than one name, `read` splits each line into fields, as in the chapter on variables:

```bash
while read -r name g1 g2 g3; do
  echo "$name got $g1 on the first test"
done < grades.txt
```

For a CSV, the separator is the comma: `IFS=,` before `read` changes the separator for it alone. The header goes through the loop too, but its line has no `North` and does not show up:

```bash
while IFS=, read -r date region product quantity price; do
  if [ "$region" = North ]; then
    echo "$date: $quantity x $product"
  fi
done < sales.csv
```

## The pipe that loses the variable

Reading with `cat file | while` looks the same as `while ... done < file`, and almost is. The difference shows up when the loop changes a variable:

```bash
total=0
cat sales.csv | while IFS=, read -r date region product quantity price; do
  if [ "$region" = South ]; then total=$((total + quantity)); fi
done
echo "through the pipe: $total"
total=0
while IFS=, read -r date region product quantity price; do
  if [ "$region" = South ]; then total=$((total + quantity)); fi
done < sales.csv
echo "with <: $total"
```

Each part of a pipeline runs in a separate process, a **subshell**: a copy of the shell, born with all of the script's variables and changing only its own copies of them. The `while` after the `|` added up the total in the copy, and the copy ended along with the pipeline; the script's `total` stayed 0. With `< sales.csv`, the loop runs in the script itself, and the value sticks.

```figure pipe-subshell
The same sum, through the pipe and with <. In the pipe, a copy of the shell does the adding, and it ends with the loop.
```

`$( )` and parentheses, `( … )`, create a subshell too, and the rule is the same: what changes in there does not come back. The chapter on processes shows what it inherits and what it does not.

When the data comes from a command rather than a file, `done < <(command)` keeps the loop in the script: `<(command)` behaves like a file holding the command's output. From bash 4.2 on there is also `shopt -s lastpipe`, which runs the last part of a pipeline in the shell itself; macOS's 3.2 does not have it.

## break and continue

`continue` skips to the next pass of the loop, and `break` leaves it for good. This loop passes over the `INFO` lines without doing anything, shows the warnings and stops at the first error:

```bash
while read -r date time level rest; do
  [ "$level" = INFO ] && continue
  echo "$time $level $rest"
  [ "$level" = ERROR ] && break
done < app.log
```

`continue` is the usual way to ignore blank lines and comments in a configuration file: `case $line in '#'* | '') continue ;; esac` right at the start of the loop.

## When not to write the loop

A shell loop is slow on a big file, because bash interprets the body again for every line. Adding up a column of a 100,000-line CSV took 0.44 seconds here with `while read` and 0.06 with `awk`. And that is without creating a single process. A `$(basename "$name")` in the body costs about 1.4 thousandths of a second, and over 100,000 passes that would be more than two minutes. More importantly, a lot of what seems to call for a loop is already a ready-made command. Counting matching lines is `grep -c`; adding up a column is a job for `awk`; counting how many times each value shows up is a pipeline:

```bash
tail -n +2 sales.csv | cut -d, -f2 | sort | uniq -c
```

Click **Stages** to see what each part does: `tail` drops the header, `cut` keeps the region column, `sort` puts equal ones together and `uniq -c` counts each group. The in-depth guides, after the course, cover these tools one by one. Save the loop for when each line calls for a decision or a different command.

## Options: a script that takes -n and -v

A script like `peek -v -n 3 grades.txt` receives everything in a single list, and has to tell the options from the files. The standard loop looks at `$1`, decides with a `case` and uses it up with `shift`, until it finds something that is not an option:

```bash
#| set -- -v -n 3 grades.txt poem.txt
lines=10 verbose=0
while [ $# -gt 0 ]; do
  case $1 in
    -n) [ $# -ge 2 ] || { echo "-n needs a number" >&2; exit 2; }
        lines=$2; shift 2 ;;
    -v) verbose=1; shift ;;
    --) shift; break ;;
    -*) echo "unknown option: $1" >&2; exit 2 ;;
    *) break ;;
  esac
done
echo "lines=$lines verbose=$verbose"
echo "files: $*"
```

The braces around `echo` and `exit` group the two into a single command, so that `||` applies to both.

Each branch uses up what is its own. `-v` is a switch and spends one argument; `-n` takes a value and spends two. `--` ends the options, so that a file can be called `-odd.txt`. The order of the branches matters: `-*` matches every option, so it comes after the ones the script knows.

The check on `-n` is not just good manners. With `-n` alone at the end, `shift 2` asks for two arguments where there is one, fails **without using up any**, and the loop would look at the same `-n` forever.

```figure options-loop
Each pass looks at $1, decides and consumes. What is left after -- is a file name, even when it starts with a hyphen.
```

For one-letter options, bash has this loop almost ready-made: `getopts`. The list `'vn:'` says that `-v` and `-n` exist, and the colon that `-n` takes a value, delivered in `$OPTARG`:

```bash
#| set -- -vn5 grades.txt
lines=10 verbose=0
while getopts 'vn:' option; do
  case $option in
    v) verbose=1 ;;
    n) lines=$OPTARG ;;
    *) exit 2 ;;
  esac
done
shift $((OPTIND - 1))
echo "lines=$lines verbose=$verbose"
echo "files: $*"
```

This example received `-vn5 grades.txt`. `getopts` understands options glued together, handles `--` and writes the complaint about an unknown or valueless option by itself; the `*` branch only has to leave. It uses nothing up, it only counts in `OPTIND` how far it has read, and it is the `shift` after the loop that removes the options. What it does not understand is long names, like `--lines`, and for those the loop above will do.

Both stop at the first argument that is not an option. In `peek grades.txt -v`, the `-v` counts as a file name, as it does in many macOS commands.
