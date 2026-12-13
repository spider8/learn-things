## Declaring and calling

A function is a name for a block of commands. You declare it with the name, a pair of empty parentheses and the block in braces; then you call it by name, like any other command:

```bash
greet() {
  echo "Hello, $1!"
}
greet Ann
greet "Bruno Lee"
```

The parentheses always stay empty: they only tell bash this is a function. Arguments go in the call, separated by spaces, and they arrive the same way they arrive in a script. You will also see `function greet { ... }`, which works in bash and ksh; the `()` form works in every shell.

Bash reads the script from top to bottom and only knows about the function once it has gone past the declaration. Calling it earlier gives the same error as a command that does not exist:

```bash,erro:command not found
report
report() { echo "report ready"; }
report
```

That is why functions go at the top of the script, with the actual work after them. In the one-line form, the `;` before the `}` is required.

## Function arguments

Inside a function, `$1`, `$2`, `$#` and `"$@"` are the arguments **of the call**, not the script's. The script's own come back once the function returns:

```bash
set -- report.csv 10
show() {
  echo "the function got $#:"
  printf '  [%s]\n' "$@"
}
show "summer trip.jpg" grades.txt
echo "the script still has $#: $*"
```

Everything from the chapter on arguments applies here: `shift`, `${1:-default}` and, above all, `"$@"` in quotes to pass arguments along untouched. When the function needs the script's arguments, pass them in the call: `process "$@"`.

## Local variables

A variable created inside a function belongs, by default, to the whole script. If the script already had a variable with that name, the function overwrites it:

```bash
total=100
add() {
  total=0
  for n in "$@"; do total=$((total + n)); done
  echo "sum: $total"
}
add 1 2 3
echo "the script's total is now $total"
```

`local` creates the variable for that call only. It goes away when the function returns, and the outer one is left as it was:

```bash
total=100
add() {
  local n total=0
  for n in "$@"; do total=$((total + n)); done
  echo "sum: $total"
}
add 1 2 3
echo "the script's total is still $total"
```

Notice that the `n` from the `for` went into the `local` too. A loop variable is a variable like any other, and a `for i` inside a function wrecks the `for i` of whoever called it. Make every variable the function creates `local`, and it no longer depends on what exists outside.

## Returning text, returning a status

A function has no `return value` like in other languages. It has two outputs, and each one is for something different. To hand back **text**, the function prints it and the caller captures it with `$( )`, as it would with any command:

```bash
average() {
  awk -v a="$1" -v b="$2" -v c="$3" 'BEGIN { printf "%.1f\n", (a + b + c) / 3 }'
}
result=$(average 8.5 7.0 9.0)
echo "Ann's average: $result"
```

Everything the function prints ends up in the `$( )`. A progress message along the way lands in the result; send those messages to standard error with `>&2`, and the result stays clean.

`$( )` runs the function in a copy of the shell, like the `while` after a `|` in the chapter on loops. Whatever it changes in the script's variables is lost along with the copy.

To report **success or failure**, use the exit status. `return` ends the function with the number you give it, from 0 to 255; with no number, or no `return` at all, the function hands back the status of the last command it ran:

```bash
valid_port() {
  if (( $1 < 1 || $1 > 65535 )); then
    return 1
  fi
  return 0
}
valid_port 8080; echo "8080: $?"
valid_port 70000; echo "70000: $?"
```

`return` only takes numbers. `return "$text"` gives the error `numeric argument required`, and a number above 255 wraps around: `return 300` hands back 44.

## Functions that answer yes or no

Since `if` runs a command and looks at its status, a function that returns 0 or 1 goes straight into an `if`, with no `[ ]` and no comparison. Give it a name that reads like a question:

```bash
is_number() {
  local pattern='^[0-9]+$'
  [[ $1 =~ $pattern ]]
}
for v in 42 4.2 abc ""; do
  if is_number "$v"; then
    echo "[$v] is a number"
  else
    echo "[$v] is not"
  fi
done
```

The function has no `return`: its status is the one from `[[ ]]`, the last command. The same goes for a `grep -q`. This function tells whether a user exists in `users.txt`, and it works with `&&` and `||` like any command:

```bash
user_exists() {
  grep -q "^$1:" users.txt
}
user_exists ana && echo "ana exists"
user_exists zoe || echo "zoe does not exist"
```

The `^` and the `:` around the name make `grep` compare the whole login, at the start of the line: without them, `ana` would also match `mariana`.

## A function for giving up

Every script that checks things repeats the same pair of lines: write the complaint to standard error and exit with a status. A short function takes care of it, and the usual names for it are `die` or `fail`:

```bash,falha
die() {
  echo "error: $*" >&2
  exit 1
}
[ -f grades.txt ] || die "grades.txt does not exist"
[ -f prices.txt ] || die "prices.txt does not exist"
echo "this line never runs"
```

An `exit` inside a function ends the whole script, not just the function; that is what makes it useful here. `$*` joins the arguments into one piece of text, so the message can come unquoted or in several parts.

The exception is a function running in a copy of the shell: inside `$( )` or after a `|`, `exit` ends only the copy, and the script carries on. Call `die` directly from the script, not from inside a function whose output you are capturing.
