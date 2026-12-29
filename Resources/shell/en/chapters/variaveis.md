## Storing a value

A variable is a name for a piece of text. You create one with `name=value` and read it with a `$` in front of the name:

```bash
name=Ann
city="New York"
echo "$name lives in $city."
```

The `=` touches both sides. With spaces around it, the shell reads the line the usual way: the first word is a command. `name = Ann` tries to run a program called `name`, with the arguments `=` and `Ann`.

```bash,erro:command not found
name = Ann
echo "name: [$name]"
```

The variable stayed empty, and reading an empty variable, or one that never existed, is not an error: you just get empty text. That hides a lot of typos, and in the chapter on robust scripts you will see how to make bash complain about it.

In bash every variable holds text; there is no integer or decimal type. Names contain letters, digits and `_`, and do not start with a digit. By convention, your script's own variables are lowercase and environment variables, such as `HOME` and `PATH`, are uppercase.

When the name runs straight into other letters, bash has no way to know where it ends. Braces fix that: `${name}` is the same as `$name`, with the end marked.

```bash
file=report
echo "$file_2026.txt"
echo "${file}_2026.txt"
```

The first line printed just `.txt`: bash looked for a variable called `file_2026`, which does not exist.

## Double quotes and single quotes

Double quotes keep the text together as a single argument, but still replace `$name` with its value. Single quotes keep everything exactly as written, replacing nothing. A backslash protects just the next character.

```bash
item=pen
echo "Price of the $item: \$2.50"
echo 'Price of the $item: $2.50'
echo "She said \"hi\" and left."
```

Inside single quotes nothing is special, not even the backslash, so there is no way to put a single quote in there. When you need one, close, escape and reopen: `'it'\''s'` is three pieces glued into one argument.

The third form is `$'…'`: single quotes in which the backslash works. In there, `\n` is a newline, `\t` is a tab and `\'` is a single quote. `$'it\'s'` writes the same argument as before, in one piece, and it is the only one of the three where you can write a tab without pressing the Tab key.

## Without quotes, the value falls apart

A `$name` outside quotes goes through two more steps before it reaches the command. First the value is **split into words** on spaces, tabs and newlines. Then each word containing `*`, `?` or `[` becomes a **file name pattern** (a *glob*) and is replaced by the files that match it.

Watch it with a file that has a space in its name:

```bash,erro:No such file or directory
#| mkdir -p photos && echo "sun, sand and sea" > "photos/summer trip.txt"
file="photos/summer trip.txt"
cat $file
cat "$file"
```

Without quotes, `cat` got two arguments, `photos/summer` and `trip.txt`, and found neither. With quotes, it got the whole name.

The glob shows up when the text has an asterisk. In a folder holding the files `a.txt` and `b.txt`:

```bash
#| mkdir -p folder && cd folder && touch a.txt b.txt
notice="Fields marked *   are required"
echo $notice
echo "$notice"
```

Without quotes, the `*` turned into the list of files in the folder, and the three spaces became one, because `echo` got separate words and joined them with a single space. The working rule is to put quotes around every variable, `"$name"`, unless you want that splitting on purpose.

```figure quoting-three-ways
The same value with no quotes, double quotes and single quotes, step by step to the argument list. Change the value.
```

Splitting only happens to what came from a replacement, `$name`, `$( )` or `$(( ))`, and is outside quotes. What you typed was already cut before that, when the line was read. And there are places where it does not happen even without quotes: in an assignment, like `copy=$name`, inside `[[ ]]` and in `case $name in`. Bash expects a single value there, and has nothing to split it into.

The empty value is the most treacherous case. Without quotes it does not become an empty argument: it **vanishes**. If `folder` is empty, `ls $folder` runs `ls` with no argument at all and lists the current folder, as if everything were fine. `ls "$folder"` gets an empty argument, finds nothing by that name and says so.

The quotes do not have to cover the whole word, because pieces that touch form a single argument. `"$folder"/*.txt` protects the value and leaves the asterisk free, and that is how you ask for the `.txt` files of a folder with a space in its name.

What decides where the value is cut is the variable `IFS`, which starts out holding three characters: space, tab and newline. Several of them in a row count as a single cut. With another separator the rule changes: each one cuts, and two in a row leave an empty field between them.

```bash
line="ana:admin::recife"
IFS=:
printf '[%s]\n' $line
```

A change like that holds for the rest of the script, and everything that depends on spaces starts going wrong further down. That is why `IFS` almost always appears right before a `read`, where it applies to that command alone, as at the end of this chapter.

> If you try this in Terminal, you will get something else. zsh neither splits nor expands the value of an unquoted variable, and `cat $name` works there with any name. The rule in this chapter is the one bash follows, and so do the other shells that run scripts. To experiment with it in Terminal, type `bash` first, and `exit` to come back.

## Command substitution

`$(command)` runs the command and is replaced by what it printed, minus the trailing newlines. That is how a program's output becomes a variable's value:

```bash
south_sales=$(grep -c ,South, sales.csv)
header=$(head -n 1 sales.csv)
echo "Sales in the South: $south_sales"
echo "Columns: $header"
```

The command runs in a copy of the shell, which goes away when it ends. What it printed stays; what it changed does not: `$(cd /tmp; pwd)` is worth `/tmp`, and the script is still in the folder it was in.

The result also falls apart without quotes. Here the two lines of the poem reach `echo` as loose words in the first case, and as a single text, with the newline in the middle, in the second:

```bash
echo $(head -n 2 poem.txt)
echo "$(head -n 2 poem.txt)"
```

You will run into the old form, with backticks (`` `date` ``), in older scripts. It does the same thing, but gets hard to read when one goes inside another; prefer `$( )`.

## Arithmetic with $(( ))

Since everything is text, `1 + 1` is not a sum to the shell. Arithmetic goes inside `$(( ))`, and in there variable names do not need the `$`:

```bash
quantity=12
cents=1890
total=$((quantity * cents))
echo "Total: $total cents"
echo "7 / 2 = $((7 / 2)), remainder $((7 % 2))"
quantity=$((quantity + 1))
echo "Now there are $quantity"
```

Bash arithmetic is **integers only**: division drops the decimals, and `%` gives the remainder. A number with a decimal point is not even accepted:

```bash,erro:invalid arithmetic operator
price=18.90
echo "double: $((price * 2))"
echo "the line above printed nothing"
```

For decimals, call another program. `awk` does the math and formats the result with its own `printf`. `bc` is a calculator that reads the expression from its input, and `scale` sets how many decimal places it divides to:

```bash
awk 'BEGIN { printf "%.2f\n", 50 / 3 }'
echo "scale=2; 50 / 3" | bc
```

`awk` gave `16.67` and `bc` gave `16.66`: `printf` rounds, and `bc` cuts off at the requested scale. When the answer has to be rounded, use `awk`.

Integers have limits too, and bash does not warn you when you go past them. They take 64 bits and reach 9223372036854775807; one more wraps around and comes out negative. Division cuts towards zero, which is why `-7 / 2` is `-3`, with remainder `-1`. And a number that starts with zero is read in base 8, where there is no digit 8:

```bash
echo $((9223372036854775807 + 1))
echo "$((-7 / 2)), remainder $((-7 % 2))"
month=08
echo $((10#$month + 1))
```

The `08` of August is the usual way to find out about base 8. Without `10#`, which says to read in base 10, the last line would give `value too great for base`. And `010` gives no error at all: it is worth 8, silently.

## Reading input with read

`read name` reads **one line** from standard input and stores it in the variable. In Terminal, it waits for you to type and press Return. In an exercise, the line comes from the test, through the script's input. The examples here have no keyboard, so the input comes from a file, with `<`, or from a string, with `<<<`:

```bash
read -r header < sales.csv
echo "First line: $header"
read -r first rest <<< "Ann Marie Smith"
echo "first=$first, rest=$rest"
```

With more than one name, `read` splits the line on spaces: each word goes into a variable, and the last one gets everything left over.

Even with a single name, `read` still changes the line in two ways: it strips spaces from the start and the end, and treats backslash as an escape. To read the line exactly as it came, use `IFS=` (no separator, so no spaces trimmed) and `-r` (a backslash is just a backslash):

```bash
text='   C:\new\test   '
read line <<< "$text"
echo "[$line]"
IFS= read -r line <<< "$text"
echo "[$line]"
```

```figure read-line
Two switches, two kinds of damage: `-r` keeps the backslashes, `IFS=` keeps the spaces at the ends.
```

The `IFS=` placed right before the command applies only to that `read`, and the rest of the script keeps the normal separator. `IFS= read -r line` is the way to read a line with no surprises; you will use it a lot in the chapter on loops. To ask for something in Terminal, `read -r -p "Your name: " name` shows the text before waiting.

## Environment variables

A shell variable lives only in the shell that created it, and the programs it runs do not see it. What they see is the **environment**: a list of names and values that every process receives, as a **copy**, from whoever created it. `export` marks a variable to go into that copy:

```bash
name=Ana
export city=Recife
bash -c 'echo "child: [$name] [$city]"; city=Olinda'
echo "parent: [$name] [$city]"
```

`bash -c` creates a new process, a *child*, which runs the text in single quotes as a script. The child does not know `name`, which was not exported. It knows `city` and may change it at will, but what it changes is its own copy, which goes away when it ends.

```figure environment-copy
The child gets a copy of what was exported. What it changes dies with it.
```

The environment is how `HOME`, `PATH` and `LANG` arrive: Terminal got them from the system, and each program you open gets a copy. The `env` command, on its own, shows the whole list. To change a variable for one command only, write the assignment before it, on the same line: `TZ=UTC date` shows the time in UTC without changing the time zone for the rest of the script.

The copy only travels one way, from parent to child. When you run `bash config.sh`, the variables it creates die with it. For them to stay, the file has to run in the current shell, with `source config.sh`, or `. config.sh`, which is the old form and works in every shell:

```bash
echo 'port=8080' > config.sh
bash config.sh
echo "after bash: [$port]"
source ./config.sh
echo "after source: [$port]"
```

That is how a script reads settings written as variables, and it is why, after changing `~/.zshrc`, people run `source ~/.zshrc` and not `zsh ~/.zshrc`. `source` runs everything in the file, with all the powers of your script; use it only on files you trust.
