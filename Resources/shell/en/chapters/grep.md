## One line at a time

`grep` reads its input one line at a time and prints the lines that contain the pattern. That's all it does, and doing only that is why it shows up in almost every pipeline that handles text. The first argument is the pattern; the rest are files. With no file, it reads standard input.

```bash
grep ERROR app.log
```

The pattern is a regular expression, the subject of the next guide. For now, think of it as text to look for, always in single quotes so the shell leaves spaces, `*` and `$` alone. With spaces around it, `' 500 '` finds the status code and not a `500` buried inside some other number.

Since `grep` only filters, it also fits in the middle of a pipeline. On the second line it picks out the `POST` requests, and `cut` (from the columns guide) keeps the IP and the path:

```bash
grep ' 500 ' access.log
grep '"POST' access.log | cut -d' ' -f1,7
```

## Case, the inverse and the count

`-i` ignores the difference between upper and lower case. `-v` inverts the match: it prints the lines that do **not** contain the pattern. `-c` prints no lines at all, just how many there are:

```bash
grep -c error app.log
grep -ci error app.log
grep -vc INFO app.log
```

`-c` counts **lines**, not occurrences: a line with the pattern twice counts once. It also replaces `grep ... | wc -l`, which on macOS hands back the number with spaces in front.

`-v` shines at cleaning files up. A config file without its comments and blank lines takes two `grep -v` in a row. `^` means "start of the line" and `^$` is an empty line; the next guide covers both. Click **Stages** to watch each filter take its share out:

```bash
grep -v '^#' server.conf | grep -v '^$'
```

## Where and what: -n and -o

`-n` puts the line number in front of each result, which helps you open the file at the right spot:

```bash
grep -n WARN app.log
```

`-o` prints only the part that matched, one per line, instead of the whole line. That's what turns `grep` into a data extractor. `[a-z]*` means "lowercase letters, as many as there are"; with it, `-o` pulls the user out of each line, and the rest of the pipeline counts how many lines each one has:

```bash
grep -o 'user=[a-z]*' app.log | sort | uniq -c
```

Each option answers a different question: `-i`, `-v` and `-w` change **which** lines are chosen; `-n`, `-o` and `-c` change **what** comes out of them. The exit status only looks at the first question, whether any line was chosen:

```figure grep-options
Turn the options on and see what changes: which lines come out, which part of them, and the status at the end.
```

## The whole word and the whole line

The pattern matches anywhere in the line, including the middle of a word. Searching for `with` also finds `without`. With `-w`, the matched part has to stand alone, with something that isn't a letter, digit or `_` on both sides:

```bash
grep -n 'with' poem.txt
grep -nw 'with' poem.txt
```

`-x` goes further and requires the whole line to be the pattern. `port = 80` is inside `port = 8080`, but it isn't the whole line. An empty pattern with `-x` matches only empty lines, a short way to count them:

```bash
grep 'port = 80' server.conf
grep -x 'port = 80' server.conf || echo "no line is exactly that"
grep -cx '' server.conf
```

## Several patterns: -e and -f

To look for more than one pattern at once, give one `-e` for each. A line comes out if it matches any of them:

```bash
grep -e WARN -e ERROR app.log
```

When the list is long, or comes from somewhere else, it goes in a file, one pattern per line, and `-f` reads the file. Here are all the lines from two users, with the lines at each level counted at the end. In **Stages**, watch `cut` take the third column, the level:

```bash
printf 'user=carla\nuser=davi\n' > suspects.txt
grep -f suspects.txt app.log | cut -d' ' -f3 | sort | uniq -c
```

## Fixed text: -F

In a pattern, a dot means "any character", and a bracket opens a list of characters. That catches you off guard when you search for a price, an IP or a date. Searching for the price `2.50` also finds the size `2950` in the access log:

```bash
grep '2.50' sales.csv access.log
```

`-F` treats the pattern as fixed text: no character is special. With an unmatched bracket the difference stops being about results and becomes an error, because `grep` can't make sense of the pattern. Exit status 2 says something went wrong, not that nothing was found:

```bash,falha,erro:brackets ([ ]) not balanced
grep -cF '[12/Dec/2026:10:1' access.log
grep -c '[12/Dec/2026:10:1' access.log
```

The IP `192.0.2.1` isn't in the log, yet `grep` finds three lines: it's inside `192.0.2.14`. For IPs, combine `-F`, which gets rid of the wildcard dot, with `-w`, which demands the whole IP:

```bash
grep -c '192.0.2.1' access.log
grep -cwF '192.0.2.1' access.log
echo "status: $?"
```

With `-cwF` the count drops to 0 and the exit status becomes 1, the "not found" one. That status comes back at the end of the guide.

One mistake is still possible: an IP can show up inside the requested address, as in `/block?ip=192.0.2.14`, and that line belongs to someone else. When the column matters, and not the line, cut the column first and compare the whole line that is left:

```bash
cut -d' ' -f1 access.log | grep -cxF '192.0.2.14'
```

## Context: -A, -B and -C

An error line rarely tells the whole story. `-A n` also shows the `n` lines after it, `-B n` the ones before, and `-C n` both sides. When two stretches aren't next to each other, `grep` separates them with a `--` line.

`-B` answers "what happened right before?". The second half of the example shows the three lines leading up to the database going down, with the last disk warning in the middle:

```bash
grep -A1 ERROR app.log
echo "=========="
grep -B3 'connection lost' app.log
```

Every match opens a window of its own. When two windows touch or overlap, they become a single stretch, with no repeated line and no `--`:

```figure context-window
The window around each match. When two of them touch, the -- separator disappears.
```

## Several files and folders

With more than one file, `grep` puts the file name in front of each result, `-c` included. `-h` drops the name. `-l` prints only the names of the files that have the pattern, and `-L` the ones that don't:

```bash
grep -c ERROR app.log access.log
grep -l ERROR app.log access.log grades.txt
grep -L ERROR app.log access.log grades.txt
```

`-r` walks down through folders. `--include` limits the search to files whose name matches the glob, and `-n` shows the line. The order in which `grep` visits files depends on the system, so the `sort` at the end keeps the output the same every time:

```bash
mkdir -p project/src project/docs
printf 'x=1\n# TODO: validate the input\n' > project/src/main.sh
printf '# TODO: test with an empty file\nexit 0\n' > project/src/util.sh
printf 'TODO: write the manual\n' > project/docs/guide.md
grep -rn --include='*.sh' TODO project | sort
```

Always give `-r` a folder. Without one, `grep` searches the current folder and everything in it; if that is what you want, write `.`, so whoever reads the script doesn't have to guess.

## The exit status, -q and -m

`grep` exits with 0 when it found at least one line, 1 when it found none, and 2 when something went wrong (a missing file, a bad pattern). That's why it works straight in an `if`, as in the conditionals chapter:

```bash,erro:No such file or directory
grep -c ERROR app.log; echo "status: $?"
grep -c DEBUG app.log; echo "status: $?"
grep -c ERROR missing.log; echo "status: $?"
```

Notice that `-c` printed `0` and still exited with 1. In an `if` you want just the status, without the lines on screen: that's the job of `-q`, which prints nothing and stops reading at the first matching line:

```bash
if grep -q 'connection lost' app.log; then
  echo "the database went down at least once"
fi
```

`-m n` stops after `n` matching lines. On big files it saves time when only the first occurrence matters:

```bash
grep -m1 -n ERROR app.log
```

## Cheat sheet

```cola
grep 'pattern' file   lines that contain the pattern
-i                    ignore upper and lower case
-v                    lines that don't contain the pattern
-c                    just the number of lines
-n                    line number in front
-o                    only the matched part, one per line
-w                    the pattern as a whole word
-x                    the pattern as the whole line
-e p1 -e p2           several patterns (any one will do)
-f list.txt           patterns from a file, one per line
-F                    fixed text, no special characters
-A n  -B n  -C n      n lines after / before / on both sides
-h                    no file name in front
-l  -L                only the files that have / lack the pattern
-r folder             search folders, recursively
--include='*.sh'      with -r, only files matching the glob
-q                    nothing on the output, just the status
-m n                  stop after n matching lines
$?                    0 found, 1 not found, 2 error
```
