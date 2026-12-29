## if looks at the exit status

The shell's `if` does not evaluate an expression: it **runs a command** and looks at its exit status. Zero, success, leads to `then`; any other number leads to `else`, if there is one. The block ends with `fi`, which is `if` spelled backwards.

```bash
if grep -q ,North, sales.csv; then
  echo "There were sales in the North."
fi
if grep -q ,East, sales.csv; then
  echo "There were sales in the East."
else
  echo "No sales in the East."
fi
```

`-q` keeps `grep` quiet: it prints none of the lines it found and answers only through its exit status, 0 when it finds a match and 1 when it does not. Any command works in its place, and a `!` in front flips the answer:

```bash
if ! grep -q DEBUG app.log; then
  echo "No DEBUG lines in the log."
fi
```

## test and [ ]

To compare values, there is a command made just to answer with its exit status: `test`, also known as `[`. The closing `]` is its last argument, which is why the brackets need a space on both sides, like any argument.

It can ask about files: `-e` (exists), `-f` (is a regular file), `-d` (is a folder) and `-s` (exists and is not empty). Here, `empty.txt` is a file with nothing in it, which the `touch` on the first line creates:

```bash
touch empty.txt
file=grades.txt
if [ -f "$file" ]; then echo "$file is a file"; fi
if [ -d /tmp ]; then echo "/tmp is a folder"; fi
if [ -s empty.txt ]; then echo "empty.txt has content"; else echo "empty.txt is empty"; fi
```

With text, `=` and `!=` compare for equality, and `-z` and `-n` ask whether the text is empty or not. With integers, the operators are words: `-eq` (equal), `-ne` (not equal), `-lt` (less than), `-le` (less or equal), `-gt` (greater than) and `-ge` (greater or equal). The difference matters:

```bash
quantity=08
if [ "$quantity" = 8 ]; then echo "same text"; else echo "different text"; fi
if [ "$quantity" -eq 8 ]; then echo "same number"; fi
```

As text, `08` and `8` are different; as numbers, they are equal. And `-eq` with something that is not a number gives the error `integer expression expected`.

Inside `[ ]`, quotes around variables are mandatory. `[` is an ordinary command, and an unquoted variable goes through word splitting before it gets there. When it is empty, it vanishes, and `[` gets a comparison with one side missing:

```bash,erro:unary operator expected
answer=
if [ $answer = y ]; then echo "yes"; fi
if [ "$answer" = y ]; then echo "yes"; else echo "did not answer yes"; fi
if [ -z "$answer" ]; then echo "the answer is empty"; fi
```

With spaces in the value, the opposite happens: there are words left over, and the error is `too many arguments`.

The most dangerous bug is the one that does not complain. `[` picks what to do from the **number** of arguments it got, not counting the `]`. With none, the answer is false. With one, it is true if that argument is not empty. With two, the first is the operator, such as `-n` or `-f`, and the second is the value. With three, the middle one is the comparison. See what that does to an unquoted `-n`:

```bash
answer=
[ -n $answer ]; echo "without quotes: $?"
[ -n "$answer" ]; echo "with quotes: $?"
```

The empty variable vanished and `[ -n ]` was left: a single argument, two letters long, which is not empty. The test that was meant to ask "is there any text?" said yes, with no error at all. With the quotes, the empty value is still an argument, `[` gets two of them and the answer comes out right.

```figure test-arguments
What [ receives in each case. The most dangerous mistake is the silent one: [ -n $r ] with r empty.
```

## [[ ]], bash's own test

Bash has its own version of the test, `[[ ]]`, which is part of the language rather than a command. Inside it, variables go through neither word splitting nor globbing, so missing quotes break nothing. In exchange, `==` accepts a pattern on its right side, like the ones for file names:

```bash
file="summer trip.jpg"
if [[ $file == *.jpg ]]; then echo "it is an image"; fi
if [[ $file == "*.jpg" ]]; then echo "it is named *.jpg"; else echo "in quotes, * is just an asterisk"; fi
```

`=~` matches against a regular expression, and the parts in parentheses land in `BASH_REMATCH`. Keep the expression in a variable and use the variable without quotes: written directly in quotes, it is compared as plain text.

```bash
date=2026-11-02
format='^([0-9]{4})-([0-9]{2})-([0-9]{2})$'
if [[ $date =~ $format ]]; then
  echo "year ${BASH_REMATCH[1]}, month ${BASH_REMATCH[2]}"
fi
```

Inside `[[ ]]`, `<` and `>` compare text in alphabetical order, not numbers: `10` comes before `9`, because `1` comes before `9`. `[[ ]]` exists in bash, zsh and ksh, but not in the minimal `sh` of some systems, such as Debian's `dash`.

## Numbers with (( ))

For arithmetic and numeric comparisons, bash has `(( ))`, the same arithmetic as `$(( ))`, used as a command. Names do not need the `$`, and the operators are the ones from math: `<`, `<=`, `>`, `>=`, `==` and `!=`. The exit status is 0 when the result is true (not zero):

```bash
total=191
target=150
if (( total > target )); then
  echo "Target beaten by $((total - target))."
fi
if (( total % 2 == 1 )); then echo "$total is odd"; fi
```

A number that starts with zero is the trap here: in arithmetic, bash reads it in base 8. `070` is 56, and `08` gives `value too great for base`, because 8 is not a digit in that base. When the number comes from outside, like the month of a date, `10#$month` forces base 10: `(( 10#$month > 6 ))`.

Inside `[[ ]]`, `-eq` and the other number operators do arithmetic with both sides too, and that comes as a surprise:

```bash
value=abc
[[ $value -eq 0 ]]; echo "[[ ]]: $?"
```

The text `abc` passed for zero. In arithmetic, a word is the name of a variable, and one that does not exist is worth 0. `[ ]` would refuse it with `integer expression expected`. Worse than the wrong answer is that bash **evaluates** what is in the expression, and a value from outside can carry a hidden command, as the chapter on functions shows. Before doing arithmetic with a value you did not write, check that it holds only digits: `[[ $value =~ $number ]]`, with `number='^[0-9]+$'`.

Prefer `(( ))` for numbers and `[[ ]]` or `[ ]` for text and files. That way each comparison says, by its shape, what kind of value it expects.

## && and ||

Between two commands, `&&` runs the second only if the first succeeded, and `||` only if the first failed. They are a short `if`, used a lot to make sure something exists or to give up early:

```bash
[ -d reports ] || mkdir reports
cd reports || exit 1
echo "now in $(basename "$PWD")"
```

`cd reports || exit 1` is a habit worth having: if the folder does not exist, the script stops right there, instead of carrying on and creating or deleting files in the wrong place.

The two have the same strength, and bash reads them from left to right. `a && b || c` is `(a && b) || c`: `||` looks at the status of what came before, whoever it belongs to. That is why this line is not an `if` with an `else`. `c` runs when `a` fails, but also when `b` fails:

```bash
file=grades.txt
[ -f "$file" ] && grep -q zelda "$file" || echo "$file does not exist"
```

The file exists; what failed was `grep`, which did not find `zelda`, and the wrong message came out. When there is a real `else`, write the `if`.

```figure and-or-chain
A && B || C is not an if with an else: when A succeeds and B fails, C runs too.
```

You will also come across `-a` and `-o` inside `[ ]`, standing for "and" and "or". The shell standard itself calls them obsolete, because with odd values the reading becomes ambiguous. Write two tests: `[ -f "$a" ] && [ -f "$b" ]`.

## elif and case

For more than two paths, `elif` chains tests, and only the first one that succeeds runs:

```bash
usage=86
if (( usage >= 90 )); then
  echo "critical: disk at $usage%"
elif (( usage >= 80 )); then
  echo "warning: disk at $usage%"
else
  echo "ok"
fi
```

When every test compares the same variable against text, `case` reads better. Each branch is a pattern (the same kind as for file names), `|` separates alternatives, and `;;` closes the branch. The `*` at the end catches whatever is left:

```bash
file=report.CSV
case $file in
  *.csv | *.CSV) echo "spreadsheet" ;;
  *.txt | *.md) echo "text" ;;
  *.jpg | *.png) echo "image" ;;
  *) echo "unknown type" ;;
esac
```

`case` tries the patterns in order and stops at the first one that matches, like `elif`. It closes with `esac`, which is `case` backwards.
