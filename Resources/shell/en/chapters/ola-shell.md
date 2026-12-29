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

What the program receives is a **list of texts**, called *argv* (for *argument vector*). Item 0 is the command's name, item 1 is the first argument, and so on. The quotes are not part of any item: they are an instruction to the shell, "don't cut here", and they are gone before the program runs. `echo` has no way of knowing whether you wrote `"hi"` or `hi`, and `ls "-l"` does the same as `ls -l`.

```figure command-to-argv
From the typed line to the argument list. Quotes say where not to cut, and they are gone before the program runs.
```

What separates words is the spaces and tabs outside the quotes. Besides them, seven characters end a word even with no space around, the *metacharacters*: `|`, `&`, `;`, `(`, `)`, `<` and `>`. That is why `echo a;echo b` is two commands. And that is why `echo R&D` does not write `R&D`: the `&` ends the first command, which prints `R`, and the shell goes looking for a program called `D`. With quotes, `echo "R&D"`, the `&` is a character like any other again.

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

There are two ways to run it. `bash greeting.sh` asks bash to read the file, and the shebang is not even looked at. `./greeting.sh` runs the file as a program, and then it needs execute permission, given once with `chmod +x greeting.sh`. The `./` is needed because the shell only looks for commands in the folders of `PATH`, and the current folder is not one of them.

```console
$ chmod +x greeting.sh
$ ./greeting.sh
Hello from a script!
```

The shebang is read by the **system**, not by the shell. When you run `./greeting.sh`, the system opens the file, sees that it starts with `#!` and runs in its place the program written there, with the file's path as an argument: `/bin/bash ./greeting.sh`. A Python script that starts with `#!/usr/bin/python3` works the same way.

Each file holds nine permissions, three for each kind of person: the **owner**, the **group** and **others**. The three are read (`r`), write (`w`) and execute (`x`), and `ls -l` shows all nine in a row, with a `-` in place of each one that is missing. As a number, `r` is worth 4, `w` is worth 2 and `x` is worth 1; the sum of each trio is one digit, and `rwxr-xr-x` is 755. A new file starts out as 644, `rw-r--r--`: nobody gets the `x`, not even the person who created it. `chmod +x` adds the `x` to all three trios; `chmod 755` writes the nine permissions at once.

```figure permission-bits
Turn the permissions on and off and see what the owner can still do with the script.
```

Look at 111, where there is only `x`. The system agrees to run the file and starts bash, but it is bash that has to read the lines, and without the `r` it can't. A script needs both `r` and `x`; a compiled program needs only `x`. On a folder, `x` means something else: being able to enter it and reach the files inside.

In the exercises the app runs your script as `bash name.sh`, in a temporary folder for that test alone.

## Every command ends with a status

When a program finishes, it hands the shell a number from 0 to 255, the **exit status**. Zero means success; any other number, some kind of failure. The shell keeps the status of the last command in `$?`.

```bash,erro:No such file or directory
ls /bin/bash
echo "status: $?"
ls /does-not-exist
echo "status: $?"
```

The `ls` that did not find the file wrote a message and returned 1. On Linux, `ls` returns 2 in that case: apart from zero, each program picks its own numbers, and its manual says which. Notice that its message came out in red: it went to **standard error**, a channel separate from normal output. Well-behaved programs write results to standard output and complaints to standard error, so whoever uses the result does not get the complaints mixed in.

Your script also ends with a status: that of the last command it ran, or the number you give to `exit`. To write to standard error, redirect `echo` with `>&2`:

```bash,falha
echo "looking for the file..."
echo "error: file not found" >&2
exit 1
echo "this line never runs"
```

`exit` ends the script right away. The exit status is how a script tells whoever called it whether it worked: it is what `if`, `&&` and `||` look at. In `a && b`, `b` only runs if `a` ended with 0; in `a || b`, only if `a` failed. The chapter on conditionals comes back to all three.

## true, false and status 127

Two commands exist only for the status they return: `true` ends with 0 and `false` with 1. And when the shell cannot find the command, the status is 127:

```bash,erro:command not found
true; echo "true: $?"
false; echo "false: $?"
ehco "a typo"
echo "status: $?"
```

The script carried on after the error: by default, bash moves to the next line even when a command fails. In the chapter on robust scripts you will see how to change that.

127 has a neighbour, 126: the file exists but could not be executed, almost always because the `x` is missing. Above 128, the status says the program did not end by itself, it was killed by a signal: 130 is Ctrl-C, and the chapter on processes explains the rest. The number fits in 8 bits, so there are only statuses from 0 to 255, and anything past that wraps around: `exit 256` ends with 0, which means success, and `exit -1` ends with 255.

## Who the command is

The first word of the line is a name, and the shell has to find out whose. If the name has a `/`, like `/bin/ls` or `./greeting.sh`, it is already a path, and the shell goes straight to the file. If it does not, the shell looks in this order: a **function** defined in the script, a **builtin**, which is code inside bash itself, and last the folders of `PATH`, from left to right, stopping at the first one that has a file with that name.

```figure command-lookup
Where the shell looks for a command, in order. With a slash in the name it does not look: it goes straight to the file.
```

`type` does the same search and tells you what it found. With `-a`, it shows every owner of the name, not just the one that wins:

```bash
type cd
type awk
type -a printf
```

A program in a file runs in three beats. The shell makes a copy of itself (*fork*), the copy becomes the program you asked for (*exec*), and the shell waits for it (*wait*) to collect the exit status. A builtin goes through none of that, because the shell already is the builtin. That is why `cd` can only be a builtin: a separate program would change **its own** folder and end, and the shell's would stay the same.

Creating a process costs little, but it costs every time. On the Mac this course was written on, taking the folder off a thousand paths with the `basename` program took 1.4 seconds; with an expansion of bash itself, which you will see in the chapter on expansions, 5 thousandths of a second. Once in a script, the difference does not show. Inside a loop of a thousand turns, it is all the time the script takes. The chapter on processes shows the copy and the wait from the inside.
