## What the shell is

The shell is the program that reads what you type in Terminal and turns it into running programs. You write a line, it splits the line into words, finds the program named by the first word, hands it the other words as arguments and waits for it to finish. Then it shows the prompt again.

On macOS the default interactive shell is zsh, but the scripts in this course are **bash**, the most common shell on Linux servers, in containers and in install scripts. The app always uses the `/bin/bash` that ships with macOS, version 3.2. When something differs in newer versions, the text says so.

A shell script is just that: the same lines you would type, kept in a file so you can run them again as often as you like.

```bash
echo "Hello, shell!"
date +%Y
```

Click **Run**. `echo` writes its arguments to the output and ends the line. `date` is a separate program, in `/bin/date`, and `+%Y` is the argument that asks for just the year.

## Commands and arguments

The shell splits the line on spaces. The first word is the command; the others are arguments, and each program decides what to do with them. Options are arguments that start with `-` by convention, not by any rule of the shell.

```bash
echo one   two      three
echo "one   two      three"
```

On the first line `echo` got three arguments and joined them with one space each. On the second, the quotes made the whole text, spaces included, arrive as a single argument. That difference, between what becomes one word and what becomes several, is the source of half the bugs in shell scripts, and it comes back in the next chapter.

Several commands can share a line, separated by `;`. Everything after a `#` at the start of a word is a comment.

```bash
echo first; echo second   # two commands, one line
```

## printf: formatted output

`echo` is fine for sentences. To control the format, use `printf`: the first argument is a template, and each `%s` is replaced by the next argument. It does not end the line by itself; the `\n` in the template does.

```bash
printf '%s is %s years old\n' Ana 31
printf '%-8s|%5s|\n' pen 2.50 notebook 18.90
printf '%05.1f\n' 3.14159
```

`%-8s` takes 8 columns aligned left; `%5s`, 5 columns aligned right. When there are more arguments than `%` signs, `printf` reuses the template, which is why the second line printed two lines. `%d` is for integers and `%f` for numbers with decimals.

One catch with accented letters: in bash 3.2 the width counts bytes, not letters. An `é` or a `ç` takes two bytes, and a column holding one comes out one position short.

> Prefer `printf` when the output has to be exact. `echo` behaves differently across shells and systems (`-n` and `-e` are not the same everywhere), and the basic formats of `printf` work in all of them.

Only the decimal separator changes, with the language. Numbers here use a point because the app runs every script with the English locale (`LANG=en_US.UTF-8`), whatever language the app itself is in; in a Terminal set to Portuguese or German, `printf '%.2f' 3.14` gives `invalid number`, because it expects `3,14`. With `export LC_NUMERIC=C` at the top of the script, the point works on any machine.

## A script file

To become a script, the lines go into a file, by convention ending in `.sh`. The first line, the *shebang*, says which program should read the file when it is run directly:

```bash,ignore
#!/bin/bash
# greeting.sh: says hello
echo "Hello from a script!"
```

There are two ways to run it. `bash greeting.sh` asks bash to read the file, and the shebang is not even looked at. `./greeting.sh` runs the file as a program, and then it needs the execute bit, given once with `chmod +x greeting.sh`. The `./` is needed because the shell only looks for commands in the folders of `PATH`, and the current folder is not one of them.

```console
$ chmod +x greeting.sh
$ ./greeting.sh
Hello from a script!
```

In the exercises the app runs your script as `bash name.sh`, in a temporary folder for that test alone.

## Every command ends with a status

When a program finishes, it hands the shell a number from 0 to 255, the **exit status**. Zero means success; any other number, some kind of failure. The shell keeps the status of the last command in `$?`.

```bash,erro:No such file or directory
ls /bin/bash
echo "status: $?"
ls /does-not-exist
echo "status: $?"
```

The `ls` that did not find the file wrote a message and returned 1. Notice that its message came out in red: it went to **standard error**, a channel separate from normal output. Well-behaved programs write results to standard output and complaints to standard error, so whoever uses the result does not get the complaints mixed in.

Your script also ends with a status: that of the last command it ran, or the number you give to `exit`. To write to standard error, redirect `echo` with `>&2`:

```bash,falha
echo "looking for the file..."
echo "error: file not found" >&2
exit 1
echo "this line never runs"
```

`exit` ends the script right away. The exit status is how a script tells whoever called it whether it worked: it is what `if`, `&&` and `||` look at, as you will see in the chapter on conditionals.

## true, false and status 127

Two commands exist only for the status they return: `true` ends with 0 and `false` with 1. And when the shell cannot find the command, the status is 127:

```bash,erro:command not found
true; echo "true: $?"
false; echo "false: $?"
ehco "a typo"
echo "status: $?"
```

The script carried on after the error: by default, bash moves to the next line even when a command fails. In the chapter on robust scripts you will see how to change that.
