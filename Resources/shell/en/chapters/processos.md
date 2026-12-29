## Process: a program running

A **process** is a program being run. There is only one `/bin/ls` file, but if three windows run `ls` at the same time there are three processes, each with its own memory. The system gives each one a number, the **PID**. In bash, `$$` is the number of the shell running the script, and `$PPID` is that of whoever created it, the **parent**:

```bash
echo "I am process $$, created by $PPID"
ps -o pid,ppid,command -p $$
```

Besides the program and its memory, a process has a current folder, an environment (the exported variables) and a descriptor table. It gets all three from its parent at birth, **as a copy**. The child can change its copy as much as it likes, and the parent never finds out. That is why a script cannot change the folder of the Terminal that called it.

In the other direction, from child to parent, very little gets across. What the child writes goes out through the descriptors, and when it ends it leaves a number, the exit status. That number only has room for 0 to 255, and a larger value wraps around:

```bash
bash -c 'exit 300'
echo "300 became $?"
```

## Fork, exec and wait

To run an external program, bash asks the system for three things. **Fork** creates a new process that is a copy of bash, with the same variables, the same folder and the same descriptors. **Exec**, asked for by the copy, replaces the program inside it: bash goes out, `/bin/ls` comes in, and the process number stays the same. **Wait**, asked for by the original bash, waits for the copy to end and collects its status, which goes into `$?`.

Between fork and exec, what is running is still bash, only inside the copy. That is where it opens the files of the redirections and changes the rows of the table, without spoiling the shell's own.

```figure fork-exec-wait
What the shell does for every external command. Compare it with cd, which creates no process at all.
```

The figure shows where the statuses from the first chapter come from. 127 and 126 belong to the copy, which could not become the program. A status above 128 means a signal killed the process before it could choose its own.

A builtin, like `cd` or `read`, runs inside bash itself, with none of this. It has to: a `cd` done in a child would change the child's folder. It is also cheaper. On this Mac, a thousand calls to `basename` in a loop took 1.4 seconds, and the same job with `${path##*/}`, which creates no process, took 0.005.

`exec` exists as a command too. `exec program` skips the fork: bash itself becomes the program, and the lines below do not run. You will see it at the end of scripts that only prepare the environment and hand their place over to another program.

```bash
echo "getting ready"
exec echo "now the process belongs to echo"
echo "this line never runs"
```

## A subshell or another bash

Sometimes bash does the fork and leaves out the exec. The child is still bash, and since it is a copy of the memory, it has every variable, even the ones that were not exported. That is a **subshell**. Parentheses create one, and so do `$( )`, `&` and each part of a pipeline.

`bash script.sh`, on the other hand, does the fork **and** the exec. The child starts from scratch as a new bash and only knows what came through the environment. And two forms create no process at all: braces, which only group, and `source`, which reads a file and runs its lines in the current shell.

| Form | Creates a process? | Sees a variable that was not exported? | Changes your shell? |
| --- | --- | --- | --- |
| `{ …; }` and `source file` | no | yes | **yes** |
| `( … )`, `$( )`, `&` and pipelines | yes, a copy | yes | no |
| `bash file` | yes, a new bash | no | no |

```figure subshell-or-child
The same commands in six forms. See what the box gets when it is born and what is left when it goes.
```

A subshell is a good place for a `cd` that should not leak out. When the parentheses close, the script is still in the folder it was in:

```bash
mkdir -p backup
( cd backup && echo "inside: ${PWD##*/}" > where.txt )
cat backup/where.txt
[ -e where.txt ] || echo "out here there is no where.txt"
```

One trap: inside a subshell, `$$` still shows the script's number, because it was copied along with everything else. It is no good for giving different names to files from different subshells.

## In the background: & and wait

An `&` at the end of a command tells bash to fork and not wait. The script moves on right away, and `$!` holds the PID of the child that just left. Later, `wait` with that number waits for the child and returns **its status**:

```bash
sleep 0.2 &
child=$!
echo "sleep is running, and I am already here"
wait "$child"
echo "it ended with $?"
```

This is how you do several slow things at the same time, like downloading three files. The care is at the end. A bare `wait` waits for every child, but returns 0 even when one of them failed. To know who failed, keep the numbers and wait for them one at a time:

```bash
task() { sleep 0.2; [ "$1" -ne 2 ]; }
pids=""
failed=0
for n in 1 2 3; do
  task "$n" &
  pids="$pids $!"
done
for pid in $pids; do
  wait "$pid" || failed=$((failed + 1))
done
echo "failed: $failed"
```

`$pids` has no quotes on purpose. It holds nothing but numbers, and word splitting is what hands them to the loop one by one. In the next chapter, an array does this job without relying on that.

```figure background-wait
Three tasks one after another and side by side. A bare wait waits, but only wait with the pid tells you who failed.
```

The three tasks took the time of one. That holds when they spend their time waiting, for the network or the disk. If all of them use the processor, the gain stops at the number of cores. For hundreds of tasks, starting them all at once is no good either; `xargs -P 4`, from the guide to `find` and `xargs`, runs four at a time.

The output of simultaneous tasks comes out mixed, in the order each one writes. When that matters, send each one to a file of its own and put them together after the `wait`. And `wait -n`, which waits for the next one to finish, only exists from bash 4.3 on.

## Signals: a notice with a number

A **signal** is a notice the system delivers to a process. It carries no text, only a number, and it can arrive at any moment. If the program has not said what to do with that signal, the default reaction applies, and that is almost always to die.

| Signal | Number | Where it comes from | What happens |
| --- | --- | --- | --- |
| `HUP` | 1 | the Terminal window was closed | dies |
| `INT` | 2 | Ctrl-C | dies |
| `KILL` | 9 | `kill -9` | dies, with no way to react |
| `PIPE` | 13 | wrote to a pipe with no reader | dies |
| `TERM` | 15 | `kill`, with no option | dies |
| `TSTP` | 18 | Ctrl-Z | stops, and can go on later |

The numbers are the ones on macOS. The first five are the same on Linux, but there `TSTP` is 20, and 18 is `CONT`, which sets a stopped process going again. In a script, write the signal's name, which works on both: `kill -s TERM`.

The `kill` command has a bad name: what it does is send a signal, and the default is TERM. A process killed by a signal never got to choose a status, so bash puts 128 plus the number in `$?`. `kill -l` does the sum backwards:

```bash,erro:Killed: 9
sleep 5 &
kill -9 $!
wait $!
echo "status: $?"
kill -l 137
```

Bash reports on standard error that the child was killed. Status 137 in a server's log is an old acquaintance: most often, it was the system that killed the program for lack of memory.

To end a program, start with TERM, which is a request. It gives the program the chance to save what it has and delete its temporary files. `-9` is not delivered to the program, the system simply ends it, and whatever was half done stays half done. Leave it for the ones that did not answer TERM.

## Reacting to a signal: trap

`trap 'commands' SIGNAL` replaces the default reaction with the commands you write. The `$$` in the example makes the script send the signal to itself, standing in for someone pressing Ctrl-C:

```bash
trap 'echo "got the Ctrl-C"' INT
kill -s INT $$
echo "and carried on"
```

The script **carried on**. The `trap` replaced the default reaction, which was to die, and its commands do not say to leave. Whoever uses a script like this presses Ctrl-C, sees the message and cannot stop it.

If you do need to handle INT, end the `trap` by restoring the default reaction and sending the same signal again. That way the script dies by the signal, and whoever called it sees the 130 and knows there was a Ctrl-C:

```bash,falha
trap 'echo "tidying up"; trap - INT; kill -s INT $$' INT
kill -s INT $$
echo "this line never runs"
```

Most of the time you do not need to. To delete temporary files, `trap … EXIT` is enough: it runs at a normal end, on an `exit`, on a Ctrl-C or on a TERM, and does not get in the way of Ctrl-C. Only KILL escapes it, because it lets bash do nothing more. The chapter on robust scripts starts from it, and also shows when the `trap` runs if there is a slow command in front.

Ctrl-C has a reach of its own, too. Terminal sends INT to every process in front, the script and whatever command it is running, while a `kill 1234` goes only to 1234. And a child that a script puts in the background is born ignoring INT: after Ctrl-C, it goes on. If it must not be left behind, the EXIT `trap` is the place to `kill` it.

## Jobs: several commands in one window

In Terminal, bash gives a small number to each command it keeps track of, and calls it a **job**. A job is in front, holding the keyboard, or behind, running without it, or stopped. Ctrl-Z stops the one in front, `bg` makes it go on behind, `fg` brings it to the front, and `jobs` lists them all. Here is a whole session:

```console
$ sleep 60
^Z
[1]+  Stopped                 sleep 60
$ bg
[1]+ sleep 60 &
$ jobs
[1]+  Running                 sleep 60 &
$ fg
sleep 60
^C
$ echo $?
130
```

The usual case is a command that takes longer than you expected and holds the window up. Ctrl-Z and `bg` give you the prompt back without starting the work over. With more than one job, `%1` and `%2` say which one you mean: `fg %2`, `kill %1`. In zsh, Terminal's default shell, the commands are the same and the messages change a little, like `suspended` instead of `Stopped`.

```figure job-control
A job and its states. Press the keys and watch the transcript: Ctrl-C only reaches the one in front.
```

When the window closes, its jobs get HUP and die, even the ones that were behind. For work that has to survive, start it with `nohup command &`, which makes it ignore HUP and keeps the output in `nohup.out`. If it is already running, `disown` takes it off the shell's list, and the notice is not sent.

Inside a script this control is switched off, and `fg` and Ctrl-Z have no use. What you use there is `&`, `$!` and `wait`.
