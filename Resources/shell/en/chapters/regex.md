## A pattern, not text

A regular expression, or regex, describes a set of strings instead of a single one. `grep`, `sed` and `awk` all use them, and nearly everything that holds for one holds for the others. In this guide the examples use `grep -o`, which shows exactly the part that matched.

Most characters match themselves. A few are special. The dot `.` matches any single character. The star `*` repeats whatever comes before it zero or more times, so `.*` means "anything, including nothing". Here are the checkouts that took between 400 and 499 milliseconds:

```bash
grep 'checkout took=4..ms' app.log
```

`^` pins the pattern to the start of the line, and `$` to the end. Without them, the pattern matches anywhere. With both, it has to fill the whole line:

```bash
grep '^#' server.conf
grep '00$' server.conf
grep -c '^$' server.conf
```

Always write the regex in single quotes. Inside them the shell touches nothing; without them, `*` becomes a glob, `$` becomes a variable and the backslash vanishes before it reaches `grep`.

## Character classes

Brackets match **one** character from the list: `[aeiou]` is a vowel, `[0-9]` a digit, `[a-z]` a lowercase letter. A `^` right after the `[` inverts the list: `[^0-9]` is anything but a digit. Here are the 4xx and 5xx status codes, counted by code:

```bash
grep ' [45][0-9][0-9] ' access.log | cut -d' ' -f9 | sort | uniq -c
```

Ranges like `a-z` follow character order and leave out accented letters. The POSIX classes, written with a bracket and colons **inside** another bracket, respect the language: `[[:alpha:]]` (letter), `[[:digit:]]` (digit), `[[:alnum:]]` (letter or digit), `[[:upper:]]`, `[[:lower:]]`, `[[:space:]]` (space, tab) and `[[:punct:]]` (punctuation):

```bash
echo 'café, résumé, naïve' | grep -o '[a-z][a-z]*'
echo 'café, résumé, naïve' | grep -o '[[:alpha:]][[:alpha:]]*'
```

Shortcuts like `\d` (digit) and `\w` (letter, digit or `_`) come from other languages and aren't part of POSIX. The macOS `grep` accepts both, Linux's `grep` won't take `\d` without `-P`, and macOS `sed` reads `\d` as the letter `d`, without a warning:

```bash
echo 'order 42' | grep -o '\d\d'
echo 'order 42' | sed 's/\d/N/'
echo 'order 42' | sed 's/[0-9]/N/'
```

`sed` replaced the `d` in `order`. In scripts, use `[0-9]` and the POSIX classes, which work everywhere.

## Basic and extended

There are two regex grammars. The **basic** one (BRE) is the default for `grep` and `sed`. The **extended** one (ERE) comes with `grep -E` and `sed -E`, and it's the only one `awk` knows. The difference is which characters are special without a backslash: in extended, `+`, `?`, `|`, `( )` and `{ }` are operators; in basic, they're plain text:

```bash
echo 'aaa a+ b' | grep -o 'a+'
echo 'aaa a+ b' | grep -oE 'a+'
```

In extended, `+` is "one or more times", `?` is "zero or one time" and `{n,m}` is "from n to m times" (`{4}` exactly 4, `{4,}` 4 or more). The `took=` values with four digits are the actions that went past one second:

```bash
grep -oE 'took=[0-9]{4,}ms' app.log | cut -d= -f2 | sort -n
```

`?` makes the previous item optional. The American and British spellings of a word fit in a single pattern:

```bash
echo 'color, colour, colouur' | grep -oE 'colou?r'
```

Basic has the same repetitions with backslashes, `\{4,\}` instead of `{4,}`:

```bash
grep -o 'took=[0-9]\{4,\}ms' app.log
```

`\+` and `\?` also work in basic mode in both the macOS and GNU `grep`, but they're extensions. When in doubt, use `-E`: the pattern reads cleaner and behaves the same in `grep`, `sed -E` and `awk`.

## Groups and alternatives

In extended, `|` separates alternatives: `login|logout` matches one or the other. Parentheses mark how far the alternative reaches, and without them `action=login|logout` would mean `action=login` or a bare `logout`:

```bash
grep -E 'action=(login|logout)' app.log | grep -o 'user=[a-z]*' | sort | uniq -c
```

A group can also be repeated as a block. An IPv4 address is "digits and a dot" three times, then more digits:

```bash
grep -oE '^([0-9]{1,3}\.){3}[0-9]{1,3}' access.log | sort -u
```

## Backreferences

In basic mode, the text each `\( \)` group matched is saved, and `\1` repeats that same text later in the pattern. That's how you find a doubled word:

```bash
#| printf 'the the cat\nbig gecko\njust a sentence\n' > sentences.txt
grep -n '\([[:alpha:]][[:alpha:]]*\) \1' sentences.txt
```

The second line matched with no doubled word: the group took the `g` at the end of `big`, and `\1` found the `g` at the start of `gecko`. What's missing is requiring the group to start and end at a word boundary. In `grep`, `\<` marks the start of a word and `\>` the end:

```bash
#| printf 'the the cat\nbig gecko\njust a sentence\n' > sentences.txt
grep -n '\<\([[:alpha:]][[:alpha:]]*\) \1\>' sentences.txt
```

Backreferences belong to basic mode. The macOS and GNU `grep -E` accept `\1` too, but POSIX doesn't promise it, and in `sed` their natural home is the replacement, as the sed guide shows. Word boundaries vary as well: `grep` on both systems understands `\<`, `\>` and `\b`, but macOS `sed` only understands `[[:<:]]` and `[[:>:]]`. When the word is the whole pattern, `grep -w` does the job without any of this.

## Greedy by nature

A repetition grabs as much as it can. `user=.* ` means "from `user=` to the **last** space in the line that still lets the pattern match", not to the first one:

```bash
grep -o 'user=.* ' app.log | head -3
```

The way to stop at the first space is to keep the `.` from swallowing spaces: `[^ ]*`, "anything but a space". The same idea works for quotes (`"[^"]*"`), tags (`<[^>]*>`) and CSV fields (`[^,]*`):

```bash
echo '<b>one</b> and <b>two</b>' | grep -o '<b>.*</b>'
echo '<b>one</b> and <b>two</b>' | grep -o '<b>[^<]*</b>'
grep -o 'user=[^ ]*' app.log | head -3
```

Some languages have lazy repetitions, like `.*?`. Neither basic nor extended does. The macOS `grep` happens to accept `.*?`, but `sed` on the same machine refuses it with `repetition-operator operand invalid`; `[^x]*` is what works in `grep`, `sed` and `awk`, on any system.

## Escaping what's special

To search for a special character as itself, put a backslash before it: `\.` is a dot, `\*` a star, `\$` a dollar sign. Another way is to put it alone in brackets, where almost everything loses its powers: `[.]`, `[*]`, `[$]`. Here are the file names requested in the log, with a real dot before the extension:

```bash
grep -oE '/[a-z-]+\.(html|css|png|jpg|ico)' access.log | sort | uniq -c | sort -rn
```

When the regex needs a shell variable, use double quotes, and then the regex's `$` and backslash need care, because the shell looks at them first. A `$` followed by a letter becomes a variable; at the end of the pattern, or before something that isn't a name, it passes through:

```bash
level=WARN
grep -c "^2026-12-12 08:[0-9:]* $level" app.log
grep -c "took=[0-9]*ms\$" app.log
```

If what comes from the user should be searched as text, not as a regex, the answer is `grep -F` from the grep guide.

## Cheat sheet

```cola
.                                       any single character
*                                       the previous item, zero or more times
^  $                                    start and end of the line
[abc]  [a-z]                            one character from the list or range
[^abc]                                  one character not in the list
[[:alpha:]]                             a letter, accented ones included
[[:digit:]]                             a digit (same as [0-9])
[[:alnum:]]                             a letter or digit
[[:space:]]                             space, tab and the like
[[:upper:]]  [[:lower:]]  [[:punct:]]   uppercase, lowercase, punctuation
grep -E  sed -E                         extended regex
+  ?                                    (extended) one or more / zero or one time
{n}  {n,}  {n,m}                        (extended) n times / n or more / n to m
\{n,m\}                                 the same, in basic
a|b                                     (extended) a or b
( )                                     (extended) group; \( \) in basic
\1                                      the text group 1 matched
\<  \>                                  start and end of a word in grep
[[:<:]]  [[:>:]]                        start and end of a word in macOS sed
[^x]*                                   up to the next x, without being greedy
\.  [.]                                 a real dot
```
