## Length and slices

Before running a command, bash replaces each `$name` with its value. With braces, it can do more than replace: measure the value, cut out a piece, swap part of it. All of this happens inside bash itself, without calling another program, so it is fast even inside a loop.

`${#name}` is the length of the value, in characters. `${name:start:length}` is a slice of it, counting from zero:

```bash
date=2026-11-02
echo "${#date} characters"
echo "year: ${date:0:4}"
echo "month: ${date:5:2}"
echo "day: ${date: -2}"
```

Without the length, the slice runs to the end. A negative start counts from the end, and the space before the `-` is required: `${date:-2}`, with no space, is the default value from the chapter on arguments, and would give the whole date.

## Trimming the start and the end

Four forms trim a pattern off the ends of the value. `#` trims from the start and `%` trims from the end; with one symbol, the cut is the shortest match, and with two, the longest. The pattern works like a file name pattern: `*` matches anything.

The most common use is splitting a path into its parts:

```bash
path=reports/2026/sales.final.csv
echo "file:   ${path##*/}"
echo "folder: ${path%/*}"
```

`${path##*/}` removes the longest piece ending in a `/`, leaving the file name. `${path%/*}` removes the shortest piece starting at a `/`, leaving the folder. They do the same as the `basename` and `dirname` commands, without starting a program for each path. They differ when there is no slash at all: for `notes.txt`, `dirname` answers `.`, the current folder, and `${path%/*}` gives back the whole `notes.txt`, because it found nothing to remove.

Once you have the name, the difference between one symbol and two shows up when there is more than one dot:

```bash
name=sales.final.csv
echo "${name%.*}"
echo "${name%%.*}"
echo "${name#*.}"
echo "${name##*.}"
```

For the extension, `${name##*.}`; for the name without the extension, `${name%.*}`, with a single `%`, so you keep the `.final`. One way to remember which is which: on a US keyboard, `#` sits before `$` and `%` after it, like the start and the end.

This is how you change the extension of many files at once:

```bash
#| mkdir texts && cd texts && touch chapter1.txt chapter2.txt "read me.txt"
for file in *.txt; do
  mv "$file" "${file%.txt}.md"
done
ls
```

`mv` does not warn you when the new name already exists: it writes over it, and the old file is gone. In a real script, check first with `[ -e "$new" ]`. And if a name may start with a hyphen, write `mv -- "$file" "$new"`: the `--` says the options are over, and what follows is a file name.

## Replacing part of the value

`${name/from/to}` replaces the first match of a pattern; with two slashes at the start, `${name//from/to}`, it replaces all of them. Without the `to`, the match is deleted:

```bash
phrase="she sells sea shells by the sea shore"
echo "${phrase/s/S}"
echo "${phrase//s/S}"
echo "${phrase// /}"
date=2026-11-02
echo "${date//-//}"
```

The pattern takes `*`, `?` and brackets, like the others. To replace only at the start or only at the end of the value, put `#` or `%` right after the first slash: `${file/#./_}` replaces the dot only when it is the first character.

From bash 4 on, `${name^^}` turns the value into uppercase and `${name,,}` into lowercase. In the bash 3.2 on macOS, both give `bad substitution` and the script stops right there. `tr` does the same in any version, and the `[:lower:]` and `[:upper:]` classes take care of accented letters:

```bash
name="josé da silva"
echo "$name" | tr '[:lower:]' '[:upper:]'
```

## Default values

The chapter on arguments showed `${1:-default}`. It is one of four siblings, all with the colon, that check whether the variable is empty or unset:

```bash
unset name
echo "1: ${name:-anonymous}"
echo "2: [$name]"
echo "3: ${name:=guest}"
echo "4: [$name]"
echo "5: ${name:+(has a name)}"
```

`:-` only uses the default in that one place, and the variable stays empty. `:=` uses it and also stores it in the variable. `:+` does the opposite of both: it gives the alternative text when the variable **has** a value, and nothing when it is empty, which is handy for adding something only when it makes sense, like a comma before the second item of a list.

The fourth, `:?`, gives up: if the variable is empty, bash writes the message to standard error and ends the script.

```bash,falha
file=
echo "processing ${file:?the file name is missing}"
echo "this line never runs"
```

## Braces

Braces generate text without looking at any files. A comma-separated list becomes one word per item, with whatever is attached before and after; two values with `..` between them become a sequence:

```bash
echo {north,south,east}.csv
echo photo{1..4}.jpg
echo {a..e}
mkdir -p project/{src,docs,tests}
ls project
```

A common use is a quick backup: `cp config.txt{,.bak}` becomes `cp config.txt config.txt.bak`. Braces are expanded before variables, which is why `{1..$n}` does not work: bash does not recognize the sequence and leaves the text as it is. To count up to a variable, use `for (( ))` or `seq` from the chapter on loops.

In bash 4, `{01..10}` pads with zeros and `{0..10..2}` counts in steps of 2. Bash 3.2 does neither:

```bash
echo {01..05}
printf 'photo%02d.jpg\n' {1..3}
```

For the zeros, `printf` with `%02d` works in every version; for the step, `seq 0 2 10`.

## Globs

The file name patterns you have already used with `for` have three pieces. `*` matches any run of characters, including none. `?` matches exactly one character. `[abc]` matches one character from the list, `[a-z]` one from the range, and `[!abc]` any one that is not in it. The range follows the language's sort order, and in macOS bash `[a-z]` also matches almost every uppercase letter; for lowercase only, use `[[:lower:]]`.

```bash
#| mkdir photos && cd photos && touch a1.jpg a2.jpg b1.jpg b10.jpg c1.png .hidden.jpg
echo *.jpg
echo ?1.*
echo [ab]1.jpg
echo [!a]*
echo .*.jpg
```

Files whose names start with a dot are left out of `*`; to get them, the dot has to be written in the pattern. And it is the shell that expands the glob, before the command runs: `echo` got the names ready-made, already in alphabetical order.

When nothing matches, the pattern stays as it is, `*` and all, and the command gets that text. `ls` then looks for a file literally named `*.txt`:

```bash,erro:No such file or directory
#| mkdir empty && cd empty
echo *.txt
ls *.txt
shopt -s nullglob
echo "with nullglob: [" *.txt "]"
```

With `shopt -s nullglob`, a pattern with no matches disappears. Be careful while it is on: `ls *.txt` in a folder with no `.txt` files becomes plain `ls`, which lists everything.
