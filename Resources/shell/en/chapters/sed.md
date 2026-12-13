## How sed reads

`sed` (*stream editor*) reads its input one line at a time, runs the commands you gave it on that line and prints the result. Then it moves on to the next one. The original file doesn't change: what comes out is an edited copy, on standard output.

The command you'll use most is `s`, for substitute: `s/find/replace/`. On the first line of the example, `sed` removes the spaces around the `=` on the lines with `port`; on the second, `grep` shows the file is still the same:

```bash
sed 's/ = /=/' server.conf | grep port
grep port server.conf
```

What goes between the slashes is a basic regular expression, the same as in the regular expressions guide. Always in single quotes, so the shell leaves `$`, `*` and spaces alone.

## Substituting: s, g and which match

With nothing after the last slash, `s` replaces only the **first** match on each line. With `g` at the end, it replaces all of them. With a number, it replaces only that match. `I` ignores case; macOS `sed` accepts it, and so does the Linux (GNU) one:

```bash
echo 'banana' | sed 's/a/o/'
echo 'banana' | sed 's/a/o/g'
echo 'banana' | sed 's/a/o/2'
echo 'Error, ERROR and error' | sed 's/error/failure/Ig'
```

GNU lets you combine a number with `g` (`s/a/o/2g`, "from the second one on"); macOS `sed` refuses with `more than one number or 'g' in substitute flags`.

The slash is just a habit. Whatever character comes right after the `s` becomes the delimiter, which saves you when the text has slashes in it. Compare replacing a path with escaped slashes and with `|`:

```bash
echo '/var/log/app.log' | sed 's/\/var\/log/\/tmp/'
echo '/var/log/app.log' | sed 's|/var/log|/tmp|'
head -3 access.log | cut -d' ' -f4 | sed 's|/|-|g'
```

With `|` as the delimiter, a slash is just a character. On the last line, the slashes in the access log date turn into hyphens; click **Stages** to watch `cut` pick out the date and `sed` swap the slashes.

## What matched: & and groups

In the replacement, `&` means "the text that matched". It's handy for decorating or marking something without repeating the pattern:

```bash
grep -o 'took=[0-9]*ms' app.log | head -3 | sed 's/[0-9][0-9]*/[&]/'
```

To reuse just a piece, capture it in a group. In a basic regex, a group is `\(` and `\)`, and `\1`, `\2`... bring each one back in the replacement. In an extended regex, turned on with `-E`, the parentheses go without backslashes. Both lines turn the date `2026-11-02` into `02/11/2026`; the second uses `|` so the slashes in the date need no escaping:

```bash
sed -n '2p' sales.csv | sed 's/^\([0-9]\{4\}\)-\([0-9]\{2\}\)-\([0-9]\{2\}\)/\3\/\2\/\1/'
sed -n '2p' sales.csv | sed -E 's|^([0-9]{4})-([0-9]{2})-([0-9]{2})|\3/\2/\1|'
```

Remember the warning from the regular expressions guide: macOS `sed` doesn't understand `\d`, `\w` or `\b`. Use `[0-9]`, `[[:alnum:]_]` and `[[:<:]]`.

## Picking lines: addresses and -n

A command can have an address in front, and then it only applies to the lines the address picks. The address can be a line number, `$` (the last line), a regex between slashes or a range with a comma: `3,5`, or `/start/,/end/`.

The `p` command prints the line. Since `sed` already prints every line at the end, `p` on its own doubles the lines it picks. That's why it almost always comes with `-n`, which turns off the automatic printing and lets out only what you ask for:

```bash
sed -n '1p' sales.csv
sed -n '$p' sales.csv
sed -n '3,5p' sales.csv
sed -n '/ERROR/p' app.log
```

A range with two regexes starts at the first line matching the first one and runs until the next line matching the second. It's how you pull out a section between markers, like the database block in the config file, which runs from its comment to the blank line. **Stages** shows the whole block and then `sed '1d;$d'` trimming off both ends:

```bash
sed -n '/^# Database/,/^$/p' server.conf | sed '1d;$d'
```

If the end never shows up, the range runs to the last line of the file.

## Deleting, negating and combining

`d` deletes the line: it isn't printed, and `sed` moves on to the next one. With an address, it deletes only the lines picked. Several commands go separated by `;` or each in its own `-e`. Both lines do the same thing, a config file without comments or blank lines:

```bash
sed '/^#/d; /^$/d' server.conf
sed -e '/^#/d' -e '/^$/d' server.conf
```

`!` after the address flips the choice: the command applies to the lines that **don't** match. The first command shows the log lines that aren't `INFO`; the second turns commas into semicolons on every line except the first, the header:

```bash
sed -n '/INFO/!p' app.log
sed '1!s/,/;/g' sales.csv | head -3
```

`y/abc/xyz/` swaps character for character, `a` for `x`, `b` for `y`, `c` for `z`, like `tr`. In the example, the comma becomes a semicolon too. It exists, but `tr`, from the previous guide, does the same and also takes classes and ranges:

```bash
echo 'a,b,c' | sed 'y/abc,/xyz;/'
```

## Inserting, appending and changing lines

`i\` inserts a line before the one picked, `a\` appends one after it and `c\` replaces the whole line. In macOS `sed`, the text goes on the **next line**, after the backslash; GNU takes it all on one line (`1i text`), and macOS refuses that with `command i expects \ followed by text`. The form with the line break works in both:

```bash
sed '1i\
student t1 t2 t3
' grades.txt
```

With a regex as the address, the new line goes next to every line that matches. In a script of several lines, each command gets its own: here, a new port right after `port`, and the log level line swapped for another one:

```bash
sed '/^port/a\
tls_port = 8443
/^log_level/c\
log_level = debug
' server.conf
```

## Editing the file: sed -i

So far, the file has never changed. `-i` edits in place: `sed` writes the result back into the file itself. On macOS, `-i` always takes the backup suffix as the next argument; to skip the backup, the suffix is empty, `-i ''`. On GNU it's just `-i`. The form that works on both is a suffix attached to the flag, `-i.bak`, which keeps the original in `file.bak`.

Do this on a copy while you're experimenting. The examples copy `server.conf` before touching it:

```bash
cp server.conf copy.conf
sed -i '' 's/^port = .*/port = 9090/' copy.conf
grep port copy.conf
```

```bash
cp server.conf copy.conf
sed -i.bak 's/^log_level = .*/log_level = debug/' copy.conf
grep log_level copy.conf copy.conf.bak
```

The GNU `-i`, with no suffix, gives a strange error on macOS. `sed` takes `'s/8080/9090/'` as the suffix and the file name as the script: `copy.conf` turns into the `c` command, which complains:

```bash,falha,erro:command c expects
cp server.conf copy.conf
sed -i 's/8080/9090/' copy.conf
```

## Recipes for config files

Changing a value by its key is an `s` with `^` in front, so it only touches the line that starts with the key and leaves alone a comment or another key that merely contains it (`user` is inside `db_user`). Commenting a line out means replacing its start, `^`, with `# `; uncommenting means taking the `# ` back off:

```bash
sed 's/^database = .*/database = testing/' server.conf | grep -i database
sed '/^host/s/^/# /' server.conf | grep host
sed 's/^# \(password\)/\1/' server.conf | grep password
```

Trimming spaces from the start and the end takes two substitutions, one anchored at each end. The brackets at the end are only there to show where the line starts and stops:

```bash
printf '   port = 80   \n' | sed 's/^[[:space:]]*//; s/[[:space:]]*$//' | sed 's/.*/[&]/'
```

## When to reach for awk or tr

`sed` is the tool for replacing text by pattern and picking lines by address. To swap one character for another, `tr` is shorter. To work with columns, `cut` or `awk`, from the next guide, say what you want without a regex. Both lines pick the product of each sale; the first with `sed`, the second with `cut`:

```bash
tail -n +2 sales.csv | sed 's/^[^,]*,[^,]*,\([^,]*\),.*/\1/' | head -3
tail -n +2 sales.csv | cut -d, -f3 | head -3
```

If the job involves arithmetic, totals or comparing numbers, it's `awk`. If `sed` starts needing several `-e` with groups and ranges, it's worth checking whether another tool does it in one line.

## Cheat sheet

```text
sed 's/a/b/' file         replace the first match on each line
s/a/b/g                   replace all of them
s/a/b/2                   replace only the second
s/a/b/I                   ignore case
s|/a|/b|                  another delimiter
&                         in the replacement, the text that matched
\(...\) and \1            group and backreference (basic)
-E, (...) and \1          group and backreference (extended)
-n and p                  print only the lines asked for
3p  $p  /re/p             line 3, the last line, lines that match
3,5p  /start/,/end/p      ranges of lines
d                         delete the line
/re/!cmd                  run the command where it doesn't match
cmd1; cmd2  -e c1 -e c2   several commands
y/abc/xyz/                swap character for character
i\  a\  c\                insert before, append after, change the line
                          (on macOS, the text goes on the next line)
-i ''                     edit the file in place (macOS)
-i.bak                    edit in place and keep the original (macOS and GNU)
```
