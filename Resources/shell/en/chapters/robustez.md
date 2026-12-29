## set -e: stop at the first error

By default, bash moves on to the next line even when a command fails, as you saw in the first chapter. In a script that copies, deletes or moves files, carrying on after a failure tends to make things worse. `set -e` changes that: the script ends as soon as a command fails, with that command's status.

```bash,falha
set -e
echo "copying..."
cp missing.txt copy.txt
echo "this line never runs"
```

`set -e` has limits, and they are surprising. It only acts when **nobody is looking at the status**. A command that is being tested does not count: the condition of an `if` or a `while`, the left side of `&&` or `||`, a command after `!`. That makes sense, since a failure there is an expected answer. The trouble is that the same goes for everything that runs inside a function called from those places:

```bash
set -e
check() {
  false
  echo "the function went on after false"
}
if check; then echo "and the if thought it worked"; fi
grep -q zoe grades.txt && echo "found"
echo "the script reached the end"
```

Inside the `if`, the function's `false` ended nothing, and the function finished with the status of the `echo`, which succeeded. The `grep` that did not find `zoe` got through as well, sitting on the left of `&&`.

That same line brings the script down when it is the **last** one in a function. It gets through, the function ends with `grep`'s status 1, and whoever called it alone on a line was not looking. It is the most common accident with `set -e`, and the fix is to end the function with an `if`, which returns 0 when its condition is false.

Then there are the places where the failure gets lost on the way. `$( )` does not inherit the script's `set -e`: a command that fails in the middle of it does not end it, and only the last one's status counts. `local out=$(command)` hides the failure, because the status that counts is the one from `local`. And nobody collects the status of a `<(command)`:

```bash,erro:No such file
set -e
x=$(false; echo "after")
echo "x is $x"
while read -r line; do echo "$line"; done < <(ls missing.txt)
echo "ls failed, and the script goes on"
```

```figure errexit-or-not
With set -e, does this line bring the script down? Bet before you look. In the ones that get through, either something already looked at the status, or it got lost on the way.
```

Treat `set -e` as a safety net, not as the way you handle errors. Whatever can fail in an expected way still deserves its own `if` or `|| die "..."`.

## set -u and set -o pipefail

`set -u` makes bash treat a variable that does not exist as an error, instead of replacing it with empty text. A mistyped name no longer slips by quietly:

```bash,falha,erro:unbound variable
set -u
output_file=report.txt
echo "writing to $outptu_file"
echo "this line never runs"
```

With `set -u`, an optional argument needs the default value from the chapter on arguments: `${1:-}`, with an empty default, when you only want to check whether it came. And remember the empty array in bash 3.2, from the previous chapter.

`set -u` only catches a variable that **does not exist**. One that exists and is empty gets through, and there is a case where that is expensive. Here `echo` shows the command instead of running it:

```bash
set -u
folder=""
echo rm -rf "$folder/tmp"
```

The folder that should come before `/tmp` is gone, and the command would delete the system's `/tmp`. With `"$folder/"*`, it would be everything at the root of the disk. Before an `rm -rf`, write `"${folder:?}"`, from the chapter on expansions: with the variable empty, the script stops right there, with a message.

`set -o pipefail` fixes the pipeline that hides a failure: its status becomes that of the last command that failed, not that of the last command.

```bash
grep East sales.csv | sort
echo "without pipefail: $?"
set -o pipefail
grep East sales.csv | sort
echo "with pipefail: $?"
```

## The trio, and when it gets in the way

Many scripts start with all three options together, `set -euo pipefail`. It is a good starting point, as long as you know where it brings down a script that was correct. The most common case is a command that "fails" when it finds nothing, like `grep`. This script dies quietly on its fourth line, with no message at all, because `grep -c` returns 1 when the count is zero:

```bash,falha
set -euo pipefail
south=$(grep -c ,South, sales.csv)
echo "South: $south"
east=$(grep -c ,East, sales.csv)
echo "East: $east"
```

When "found nothing" is a valid answer, tell bash so. `|| true` accepts the failure at that point, and an `if` is already a test, which `set -e` leaves alone. `|| true` has a price: it also swallows real errors, like `grep`'s status 2 when the file does not exist. To accept only "found nothing", which is status 1, write `|| [ $? -eq 1 ]` at the end of the assignment, outside the `$( )`:

```bash
set -euo pipefail
east=$(grep -c ,East, sales.csv || true)
echo "East: $east"
if grep -q ,North, sales.csv; then
  echo "there were sales in the North"
fi
```

Two more cases worth knowing. `(( n++ ))` with `n` at 0 returns status 1, because the expression is zero, and from bash 4.1 on that ends the script, as does a `[[ a = b ]]` alone on its line. The 3.2 on macOS carries on in both cases, so the bug only shows up on another machine; `n=$((n + 1))` works on all of them. And with `pipefail`, `command | head -n 1` fails with 141 when the output does not fit in the pipe, because SIGPIPE kills the writer once `head` is gone. With little output it gives 0, and that is why this bug passes the tests.

## Cleaning up on exit: trap and mktemp

A script that creates temporary files has to delete them when it ends, including when it ends because of an error halfway through. `trap 'commands' EXIT` registers commands that bash runs when the script exits: at its normal end, on an error or on Ctrl-C. Only a `kill -9` gives it no chance. And `mktemp` creates the temporary file with a name no other process is using:

```bash
tmp=$(mktemp "${TMPDIR:-/tmp}/report.XXXXXX")
trap 'rm -f "$tmp"; echo "temporary file deleted"' EXIT
grep ,South, sales.csv > "$tmp"
echo "$(grep -c . "$tmp") sales in the South"
```

`mktemp` replaces the trailing `X`s with random letters, creates the empty file and prints its path. The form with a full template works on both macOS and Linux; on macOS, `mktemp -t report` does the same in the temporary folder, but GNU's `-t` means something else. For a temporary folder, use `mktemp -d`. The single quotes in the `trap` put off reading `$tmp` until exit time.

The `trap` also runs when `set -e` ends the script. On a normal exit, on an error or on Ctrl-C, `$?` inside it is the status the script is exiting with:

```bash,falha
set -e
trap 'echo "cleanup done, status $?"' EXIT
echo "working..."
false
echo "this line never runs"
```

A signal changes when that happens. With no `trap` for TERM, bash leaves as soon as it gets one and the EXIT `trap` runs on the way out, but the command that was in front goes on running, by itself. With a `trap` for TERM, bash keeps the signal until that command ends, because it only runs a `trap` between commands. If the script has to answer right away, put the slow command in the background and wait for it with `wait`, which a signal does interrupt.

```figure trap-timeline
The same script with six different endings. See who gets the signal, when the trap runs and with what status.
```

Running EXIT when an INT, a TERM or a HUP arrives is something bash does. `zsh` and `dash`, which is the `sh` of many Linux systems, do not run it when a TERM kills them.

## Writing without leaving half a file

`command > server.conf` empties the file before the command starts. While it writes, whoever reads finds a piece of it, and if it fails halfway, the old version no longer exists. The cure is to write to another file and, when it is ready, give it the first one's name:

```bash
target=server.conf
tmp=$(mktemp "$target.XXXXXX")
trap 'rm -f "$tmp"' EXIT
sed 's/^port = .*/port = 9090/' "$target" > "$tmp"
mv "$tmp" "$target"
grep port "$target"
```

Within the same disk, `mv` copies nothing, it only changes the name, and it does so in a single move. Whoever opens the file finds the whole old version or the whole new one. Whoever already had it open goes on reading the old one until closing it.

```figure temp-then-rename
What another program sees while yours is writing. With mv, it is either the whole old version or the whole new one.
```

The temporary file has to be born in the **same folder** as the target, and that is why the `mktemp` template starts with `$target`. Between one disk and another, `mv` becomes a copy, and the swap is no longer a single move. There is a permission detail too: `mktemp` creates the file for you alone, `rw-------`, and `mv` takes that permission along. If another user reads the file, do `chmod 644 "$tmp"` before the `mv`.

After the `mv`, the `rm -f` in the `trap` finds nothing left to delete, and does not complain.

## Messages that help

When a script fails, whoever reads the message needs to know who complained and about what. The convention among system commands is to start with the program's name: `ls: missing.txt: No such file or directory`. `${0##*/}`, the trim from the chapter on expansions, gives the script's name without the folder.

`set -e` does not follow that convention: it ends the script in silence. `trap … ERR` runs at that moment, and can tell you the line and the command:

```bash,falha
set -e
trap 'echo "line $LINENO: $BASH_COMMAND failed" >&2' ERR
total=$(grep -c ,East, sales.csv)
echo "this line never runs"
```

The script used to stop with no explanation, and now there is a line to look at. For the report to work inside functions as well, use `set -E`.

Before starting the work, check for what the script needs. `command -v` tells you whether a command exists, without running it; it is part of bash, and more reliable than `which`, which varies from system to system:

```bash,falha
die() {
  echo "${0##*/}: $*" >&2
  exit 1
}
command -v awk > /dev/null || die "awk is required"
command -v pandoc > /dev/null || die "pandoc is required, and it is not installed"
echo "this line never runs"
```

Give exit statuses a fixed meaning and always use the same ones. The most common convention: 0 for success, 1 for an ordinary failure (a missing file, bad data) and 2 for a script called the wrong way, with the `usage:` message. Bash reserves the higher ones: 126 for a file that cannot be executed, 127 for a command that does not exist, and 128 plus the signal number for a process killed by that signal, such as 130 for Ctrl-C.

## Debugging with bash -x

When a script does something other than what you expected, `bash -x` shows each command before running it, with the variables already replaced by their values, and a `+ ` in front. The trace goes to standard error, apart from the script's output:

```bash,rastro:+ name=Ann
cat > greet.sh <<'END'
name=${1:-world}
echo "Hello, $name"
END
bash -x greet.sh Ann
```

To look at just one stretch, turn the trace on with `set -x` before it and off with `set +x` after. In the trace of a loop, each pass shows up with that pass's values:

```bash,rastro:+ total=7
total=0
set -x
for n in 3 4; do total=$((total + n)); done
set +x
echo "total: $total"
```

`shellcheck` finds many of these problems without running anything: unquoted variables, `$*` where `"$@"` belonged, a `cd` with no `|| exit`. It does not come with macOS (install it with `brew install shellcheck`), and when it is installed, the app shows its warnings in the Playground. Each warning has a code, like `SC2086`, with a page that explains why:

```console
$ shellcheck report.sh

In report.sh line 3:
cat $file
    ^---^ SC2086 (info): Double quote to prevent globbing and word splitting.
```

## A complete script

This script brings the course together. It takes a sales CSV and how many regions to show, checks its arguments, checks for what it needs, uses a temporary file that deletes itself, keeps the regions in an array, adds up each one with a function and ends with a pipeline. Here it runs as if it had been called with `sales.csv 3`:

```bash
#!/bin/bash
# summary.sh: the regions that sold the most in a sales CSV
set -euo pipefail

usage() {
  echo "usage: ${0##*/} file.csv [how-many]" >&2
  exit 2
}
die() {
  echo "${0##*/}: $*" >&2
  exit 1
}

#| set -- sales.csv 3
[ $# -ge 1 ] || usage
csv=$1
count=${2:-3}
number='^[1-9][0-9]*$'
[[ $count =~ $number ]] || usage
[ -r "$csv" ] || die "cannot read $csv"
command -v awk > /dev/null || die "awk is required"

tmp=$(mktemp "${TMPDIR:-/tmp}/summary.XXXXXX")
trap 'rm -f "$tmp"' EXIT

regions=()
while IFS= read -r region; do
  regions+=("$region")
done < <(tail -n +2 "$csv" | cut -d, -f2 | sort -u)
[ ${#regions[@]} -gt 0 ] || die "no sales in $csv"

total_for() {
  awk -F, -v r="$1" '$2 == r { sum += $4 } END { print sum + 0 }' "$csv"
}

for region in "${regions[@]}"; do
  printf '%s %s\n' "$(total_for "$region")" "$region"
done > "$tmp"

sort -rn "$tmp" | head -n "$count"
```

Look at the loop that reads the regions. It gets the list from a `<( )`, and if `cut` failed, neither `set -e` nor `pipefail` would notice. The script protects itself from the outside: `[ -r "$csv" ]` checks the file beforehand, and the test for the empty array checks the result afterwards.

Click **Stages** to see every region in order, before `head` keeps only the first ones. The in-depth guides that come next go through, one by one, the tools that only made a brief appearance here: `grep`, `sed`, `awk`, `sort`, `cut` and the rest.
