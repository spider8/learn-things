## Output to a file

Every program starts with three channels open: standard input (number 0), standard output (1) and standard error (2). In Terminal, input comes from the keyboard and both outputs go to the screen. A redirection changes where a channel points before the command runs, and the command never finds out.

`>` sends the output to a file, creating it or wiping out what it had. `>>` appends to the end:

```bash
echo "first" > out.txt
echo "second" > out.txt
cat out.txt
echo "third" >> out.txt
cat out.txt
```

`>` empties the file before the command starts, which is why `sort data.txt > data.txt` sorts nothing: by the time `sort` opens the file to read it, it is already empty. Write to a new file and rename it afterwards.

`<` does the opposite: the command's input now comes from a file. Many programs take the file name as an argument, and then the only difference is who opens the file, the program or the shell. You can see it with `wc`, which only shows the name when it gets one:

```bash
wc -l grades.txt
wc -l < grades.txt
```

## Standard error

`2>` redirects standard error, channel 2, the same way. With the two channels apart, the results and the complaints go to different places:

```bash
ls grades.txt missing.txt > list.txt 2> errors.txt
echo "list.txt:"; cat list.txt
echo "errors.txt:"; cat errors.txt
```

To put both in the same file, `2>&1` says "standard error goes wherever standard output points **right now**". That right now is what makes the order matter. The shell reads redirections from left to right:

```bash
ls grades.txt missing.txt > all.txt 2>&1
echo "all.txt:"; cat all.txt
ls grades.txt missing.txt 2>&1 > just-the-list.txt
echo "just-the-list.txt:"; cat just-the-list.txt
```

On the first line, standard output went to `all.txt` and then standard error followed it. On the second, standard error copied standard output's target while it was still the screen, and only then did standard output move to the file: the error message showed up on the screen, as if it were regular output.

Bash has a shortcut for the first case: `&> all.txt` is the same as `> all.txt 2>&1`. It does not exist in `sh`, and the appending form, `&>>`, only exists from bash 4 on; in 3.2, use `>> file 2>&1`.

`/dev/null` is a special file that throws away everything it gets. It is how you silence a command when only its exit status matters:

```bash
if ls missing.txt 2> /dev/null; then
  echo "found it"
else
  echo "not found, and ls kept quiet"
fi
```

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

Some commands need two files, like `diff` and `comm`, and sometimes what you have is the output of two commands. `<(command)` runs the command and behaves like the name of a file holding its output, with no temporary file. It is the same trick as `done < <(command)` from the chapter on loops.

`comm` compares two sorted lists. With `-23`, it shows only the lines that are in the first one and not in the second; here, the system users with no grades:

```bash
comm -23 <(cut -d: -f1 users.txt | sort) <(cut -d' ' -f1 grades.txt | sort)
```

The logins `ana` and `davi` show up because in `grades.txt` the same students are `ann` and `david`. `diff <(sort a.txt) <(sort b.txt)` compares two files regardless of the order of their lines. Process substitution exists in bash, zsh and ksh, but not in `sh`.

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

The last line reads the report back: the three sales, with only the product and the quantity, from smallest to largest. The file is opened once, instead of on every `>>`, and the group can also feed a pipeline: `{ ...; } | sort`. With parentheses instead of braces, the group runs in a copy of the shell, and a `cd` or a variable inside it does not change the rest of the script.
