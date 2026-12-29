## Output to a file

A running program is a *process*, and every process has a table of **file descriptors**. Each row of the table has a number and points at an open file, and it is by number that the program reads and writes. The first three have agreed roles: 0 is standard input, 1 is standard output and 2 is standard error. From 3 on come the files the program opens by itself.

The program does not open the first three, it **inherits** them. The table is copied from whoever created it, and in Terminal the three numbers point at the window because your shell's do too. A redirection changes that copy before the program starts. `> out.txt` means "open `out.txt` and put it on row 1", and the program, which only knows the number, never finds out.

`>` sends the output to a file, creating it or wiping out what it had. `>>` appends to the end:

```bash
echo "first" > out.txt
echo "second" > out.txt
cat out.txt
echo "third" >> out.txt
cat out.txt
```

`>` empties the file before the command starts, which is why `sort data.txt > data.txt` sorts nothing: by the time `sort` opens the file to read it, it is already empty. Write to a new file and rename it afterwards.

The same `>` wipes out, without asking, a file you meant to keep. With `set -C`, it starts refusing a file that already exists, and whoever does want to wipe it writes `>|`:

```bash,erro:cannot overwrite existing file
set -C
echo "first" > out.txt
echo "second" > out.txt
cat out.txt
echo "third" >| out.txt
cat out.txt
```

`<` does the opposite: the command's input now comes from a file. Many programs take the file name as an argument, and then the only difference is who opens the file, the program or the shell. You can see it with `wc`, which only shows the name when it gets one:

```bash
wc -l grades.txt
wc -l < grades.txt
```

## Standard error

`2>` redirects standard error, row 2 of the table, the same way. With the two outputs apart, the results and the complaints go to different places:

```bash
ls grades.txt missing.txt > list.txt 2> errors.txt
echo "list.txt:"; cat list.txt
echo "errors.txt:"; cat errors.txt
```

To put both in the same file, `2>&1` copies onto row 2 what is on row 1 **right now**. It copies the target and does not tie one row to the other, and that is what makes the order matter. The shell applies redirections from left to right:

```bash
ls grades.txt missing.txt > all.txt 2>&1
echo "all.txt:"; cat all.txt
ls grades.txt missing.txt 2>&1 > just-the-list.txt
echo "just-the-list.txt:"; cat just-the-list.txt
```

On the first line, standard output went to `all.txt` and then standard error followed it. On the second, standard error copied standard output's target while it was still the screen, and only then did standard output move to the file: the error message showed up on the screen, as if it were regular output.

```figure fd-table
The descriptor table, one redirection at a time. `2>&1` copies where standard output points at that instant.
```

Each open file also keeps a **position**, the point where the next write will land. That is why `> all.txt 2> all.txt` is no good for joining the two outputs. It opens the same file twice, each opening has a position of its own, and both start at zero:

```bash
ls grades.txt missing.txt > all.txt 2> all.txt
cat all.txt
```

`ls` wrote the error message first, and then the list, eleven bytes long, landed on top of its beginning. With `2>&1` there is a single opening, with a single position, and each write carries on from where the previous one stopped.

Bash has a shortcut for the first case: `&> all.txt` is the same as `> all.txt 2>&1`. It does not exist in `sh`, and the appending form, `&>>`, only exists from bash 4 on; in 3.2, use `>> file 2>&1`.

`/dev/null` is a special file that throws away everything it gets. It is how you silence a command when only its exit status matters:

```bash
if ls missing.txt 2> /dev/null; then
  echo "found it"
else
  echo "not found, and ls kept quiet"
fi
```

The one who opens the file of a redirection is your shell, before the command exists. That explains a common complaint: `sudo command > /etc/file` answers `Permission denied`. `sudo` gives powers to the command, but the one that tried to open the file was the shell, which has none. The fix is to leave the writing to a program that also runs under `sudo`: `command | sudo tee /etc/file > /dev/null`.

## Text inside the script

A *here document* sends several lines, written in the script itself, to a command's input. The lines run from `<<END` to a line holding only `END`; you pick the word, and `EOF` is the most common one. Variables and `$( )` are expanded as in double quotes; with the delimiter in quotes, `<<'END'`, nothing is:

```bash
name=Ann
cat <<END
Hello, $name.
You have $(grep -c . grades.txt) students.
END
cat <<'END'
Here $name stays as it is.
END
```

The delimiter line has to stand alone, against the left margin. Inside an `if` or a function, that breaks the code's indentation; with `<<-`, bash strips the leading **tabs** from every line, the last one included. Only tabs: spaces stay.

```bash
if true; then
	cat <<-END
		This text was indented with tabs,
		and <<- removed all of them.
	END
fi
```

For a single line, the *here string* `<<<` is shorter: the text after it goes to the command's input, with a newline at the end.

```bash
bc <<< "scale=2; 10 / 3"
tr ',' '\n' <<< "ana,bruno,carla"
```

## Pipes and the exit status

`|` connects one command's standard output to the next one's input. Only standard output: standard error still goes to the screen, which is why a complaint in the middle of a pipeline shows up even while the result moves on. To send both down the pipe, use `2>&1 |`.

The parts of a pipeline run **at the same time**, each in its own process. `sleep 1 | sleep 1 | sleep 1` takes one second, not three. Between each two is the **pipe**, a piece of system memory that on macOS holds up to 64 KiB. The writer puts bytes in at one side and the reader takes them out at the other. If the pipe fills up, the writer stops and waits; if it runs empty, the one that waits is the reader. That is how a pipeline with `grep` and `cut` handles a 50 GB file with little memory: only what is inside the pipe is being kept. `sort` is the exception, because it needs every line before it can write the first one.

```figure pipeline-live
What happens inside the pipe: it fills up, the writer waits, and a writer with no reader is killed by SIGPIPE.
```

The end travels through the pipe too. The reader only finds out it is over when **every** writer has closed its end, and that is why `wc -l` only answers at the end. In the other direction, a process writing to a pipe that nobody reads any more gets a signal from the system, **SIGPIPE**, and dies. That is what makes `seq 1 40000 | head -n 1` stop early: `head` left after the first line.

The status of that death is 141, which is 128 plus 13, the number of SIGPIPE. It only shows up when there is a lot of output:

```bash
seq 1 100 | head -n 1
echo "little output: ${PIPESTATUS[*]}"
seq 1 40000 | head -n 1
echo "lots of output: ${PIPESTATUS[*]}"
```

The hundred lines fit in the pipe, and `seq` had already ended well when `head` left. The forty thousand did not fit, and `seq` died writing. That is why a script that looks at these statuses passes every test and fails the day the file grows; the chapter on robust scripts comes back to this.

A program writing to a pipe gathers its output into blocks of a few KiB, instead of sending each line right away as it does on the screen. In a `tail -f app.log | grep ERROR | cut -c1-80`, the lines take a while to show up, and it all looks stuck. `grep --line-buffered` sends one line at a time.

A pipeline's exit status is the status of its **last** command. A `grep` that found nothing, at the start of the pipe, goes unnoticed:

```bash
grep East sales.csv | sort
echo "pipeline status: $?"
grep East sales.csv | sort
echo "status of each part: ${PIPESTATUS[*]}"
```

`PIPESTATUS` holds the status of every part of the last pipeline, and you have to read it right after the pipeline, because the next command already replaces it. Another way out is `set -o pipefail`, which makes the pipeline fail when any part fails; it comes back in the chapter on robust scripts.

`tee` is a T-junction in the pipe: it copies its input to a file and also to its output, and the pipeline carries on. Here the file `warnings.log` keeps the whole lines, and the screen shows only the time and the message:

```bash
grep WARN app.log | tee warnings.log | cut -d' ' -f2,4-
```

Click **Stages** to see what goes through each part. `tee -a` appends instead of wiping the file.

## Process substitution

Some commands need two files, like `diff` and `comm`, and sometimes what you have is the output of two commands. `<(command)` runs the command and behaves like the name of a file holding its output, with no temporary file. It is the same trick as `done < <(command)` from the chapter on loops. The name is real: `echo <(true)` prints `/dev/fd/63`, the descriptor where bash left the end of a pipe.

`comm` compares two sorted lists. With `-23`, it shows only the lines that are in the first one and not in the second; here, the system users with no grades:

```bash
comm -23 <(cut -d: -f1 users.txt | sort) <(cut -d' ' -f1 grades.txt | sort)
```

`diff <(sort a.txt) <(sort b.txt)` compares two files regardless of the order of their lines. Process substitution exists in bash, zsh and ksh, but not in `sh`.

## Grouping commands

To send the output of several commands to the same place, group them in braces and redirect the group once. The braces need a space after the `{`, and the last command ends with `;` or a newline before the `}`:

```bash
{
  echo "Sales report"
  echo "Sales in the North: $(grep -c ,North, sales.csv)"
  grep ,North, sales.csv
} > report.txt
tail -n 3 report.txt | cut -d, -f3,4 | sort -t, -k2 -n
```

The last line reads the report back: the three sales, with only the product and the quantity, from smallest to largest. The file is opened once, instead of on every `>>`, and the group can also feed a pipeline: `{ ...; } | sort`. With parentheses instead of braces, the group runs in a copy of the shell, a **subshell**, and a `cd` or a variable inside it does not change the rest of the script. The next chapter compares the two forms.

## Other descriptors

`exec` with no command at all applies the redirection to the shell itself, and it holds from that point to the end of the script. An `exec > log.txt 2>&1` on the first line sends everything that comes later to the file.

The numbers from 3 to 9 are free. You can open a file on one of them, write to it bit by bit and close it at the end, while normal output still goes to the screen:

```bash
exec 3> diary.txt
echo "started" >&3
echo "this goes to the screen"
echo "finished" >&3
exec 3>&-
cat diary.txt
```

`>&3` sends the output to where 3 points, and `3>&-` closes 3. The file was opened only once, and its position moved on from one write to the next; with a `>` on each `echo`, the second would have wiped out the first.

One extra number also lets you swap the two outputs, the way you swap the values of two variables. 3 keeps standard output's target, standard output gets standard error's, and standard error ends up with what 3 kept:

```bash,erro:grades.txt
ls grades.txt missing.txt 3>&1 1>&2 2>&3 | sed 's/^/complaint: /'
```

Now it is the error message that goes down the pipe, and the list, in red, went out through standard error. It is a way to run a command's complaints through `grep` or `sed` without touching its result.
