## What reaches the script

Everything you type after the script's name on the command line reaches it as an argument. The script reads its arguments by number: `$1` is the first, `$2` the second, and so on. `$0` is the name the script was called with, and `$#` says how many arguments came in.

```console
$ bash report.sh sales.csv 10 "Ann Smith"
```

In that call, `$1` is `sales.csv`, `$2` is `10` and `$3` is `Ann Smith`, space included: the quotes made the whole name arrive as a single argument, as in the previous chapter.

The examples here run without arguments. To simulate a call, use `set --`: it replaces the script's arguments with the words that follow it.

```bash
set -- sales.csv 10 "Ann Smith"
echo "script: $0"
echo "first: $1"
echo "third: $3"
echo "count: $#"
echo "fourth: [$4]"
```

Asking for an argument that did not come, like `$4`, gives empty text, just like a variable that does not exist.

## The tenth and beyond

After `$9`, the number needs braces. Without them, bash reads `$1` and glues a `0` after it:

```bash
set -- a b c d e f g h i j k
echo "$10"
echo "${10}"
```

## All at once: "$@" and $*

There are two ways to pass all the arguments along, and both only behave with quotes. `"$@"` becomes one argument for each original argument, untouched. `$*` and `$@` without quotes go through word splitting and globbing. `"$*"` joins everything into a single argument.

```bash
set -- "summer trip.jpg" notes.txt
echo '"$@":'; printf '  [%s]\n' "$@"
echo '$*:'; printf '  [%s]\n' $*
echo '"$*":'; printf '  [%s]\n' "$*"
```

Only `"$@"` delivered both names as they came. Without quotes, `summer trip.jpg` became two words; with `"$*"`, the two names became one.

```figure at-versus-star
The four ways to pass the arguments on. Only one gives back the list exactly as it came.
```

`"$@"` is an exception to the rule that quotes always give a single argument: it gives one for each original argument. With **zero** arguments it gives zero, and the command receives nothing. `"$*"` gives one empty argument in that case, which is not the same thing. Text glued to the outside sticks to the ends: with the arguments `1` and `2 3`, `"x$@y"` becomes `x1` and `2 3y`.

`"$*"` has its use when you really do want a single string. It joins the arguments with the first character of the `IFS` variable, which is normally a space. Change `IFS` to a comma, and you get a comma-separated list:

```bash
set -- ana bruno carla
list=$(IFS=,; echo "$*")
echo "guests: $list"
echo "the rest of the script joins with a space: $*"
```

The change stayed inside the `$( )`. Made outside it, it would last for the rest of the script and change all word splitting from then on.

The most common use of `"$@"` is handing the arguments to another command without breaking any of them. This script behaves like `grep` and just adds a step after it:

```bash
set -- ,South, sales.csv
grep "$@" | cut -d, -f3,4
```

## A name that starts with a hyphen

Quotes make sure a name arrives whole. They do not tell the program what it is. Whether an argument is a file or an option is up to the program itself, and almost every program looks at the first character. A file called `-list.txt` is, to `cat`, a request for options:

```bash,erro:illegal option
echo "buy bread" > ./-list.txt
cat "-list.txt"
cat -- "-list.txt"
cat ./-list.txt
```

With `rm`, a file called `-rf` would be much worse. There are two defences. `--` tells the program that the options are over, and whatever comes next is a name. `./` in front gives the same file a name that does not start with a hyphen, and works even with programs that do not know `--`. In a script that receives names from outside, write `rm -- "$file"`.

## shift: using up the arguments

`shift` drops `$1` and moves the others down one position: `$2` becomes `$1`, `$3` becomes `$2`, and `$#` goes down by one. It is how you handle the first argument separately and leave the rest in `"$@"`:

```bash
set -- Groceries rice beans coffee
title=$1
shift
echo "title: $title"
echo "$# left: $*"
```

`shift 2` drops two at once. With no arguments left, `shift` does nothing and ends with status 1.

## Default values

An optional argument needs a value when it is not given. `${1:-default}` is `$1` if it holds any text, and `default` if it is empty or missing:

```bash
set --
name=${1:-world}
lines=${2:-2}
echo "Hello, $name! Showing $lines lines:"
head -n "$lines" poem.txt
```

`:-` works with any variable, not just arguments: `${output:-result.txt}`. It does not change the variable, only what shows up in that spot. Without the colon, `${1-default}`, the default only kicks in when the argument was not given; an empty argument, `""`, stays empty.

## The usage message

A script that needs arguments should say how to call it when they are missing. The convention is a line starting with `usage:`, written to standard error, and exit status 2, the same one bash's own builtins use for "called the wrong way":

```bash,falha
set --
if [ $# -eq 0 ]; then
  echo "usage: $0 file [lines]" >&2
  exit 2
fi
echo "reading $1"
```

`if` and `[ ]` are the subject of the next chapter; for now, read the `if` line as "if the number of arguments is zero". The brackets in `[lines]` are the convention for "optional", and `$0` shows the name the script was called with, so the message stays right if someone renames the file.

The message goes to standard error so it does not get mixed into the result for someone using the script in a pipeline, and status 2 lets the caller tell "missing argument" apart from "the file does not exist", which is usually 1.

What is missing here is options, like the `-n 5` of `head`, which may or may not come and in any order. They call for a loop that uses up the arguments with `shift`, so they wait until the end of the chapter on loops.
