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

You have already met the star with another meaning, in the globs of the expansions chapter, and mixing them up is common because these are two languages that share the same signs. In a glob, `*` is any text on its own. In a regex it repeats what comes before it, and alone it means nothing. A glob also always covers the whole name, while a regex is happy with a stretch of it:

| In a glob | In a regex | Means |
| --- | --- | --- |
| `*` | `.*` | any text, including none |
| `?` | `.` | any one character |
| `.` | `\.` | a dot |
| `[!a]` | `[^a]` | one character that isn't `a` |
| `*.txt` | `^.*\.txt$` | the whole name, end to end |

```figure glob-or-regex
The same pattern read as a glob and as a regular expression. The asterisk does not mean the same thing.
```

That is why `find -name '*.txt'` and `grep '\.txt$'` find the same names with such different patterns: `find` uses globs, `grep` uses regexes.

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

```figure regex-anatomy
Each piece of the expression and the part of the IP it took, one lap of the group at a time.
```

This expression checks the **shape**, not the value: `999.1.1.1` matches too. A regex compares characters, not numbers, and "from 0 to 255" spelled out in characters is unreadable. Use the regex to find the candidates and check the value with arithmetic, in `awk` or in the shell.

## Backreferences

In basic mode, the text each `\( \)` group matched is saved, and `\1` repeats that same text later in the pattern. That's how you find a doubled word:

```bash
printf 'the the cat\nbig gecko\njust a sentence\n' > sentences.txt
grep -n '\([[:alpha:]][[:alpha:]]*\) \1' sentences.txt
```

The second line matched with no doubled word: the group took the `g` at the end of `big`, and `\1` found the `g` at the start of `gecko`. What's missing is requiring the group to start and end at a word boundary. In `grep`, `\<` marks the start of a word and `\>` the end:

```bash
#| printf 'the the cat\nbig gecko\njust a sentence\n' > sentences.txt
grep -n '\<\([[:alpha:]][[:alpha:]]*\) \1\>' sentences.txt
```

Backreferences have a price. Without one, `grep` goes through the line once, keeping track of every possibility at the same time. With one, it has to guess a length for the group, compare, go back and guess another. On a line of 2,000 `a`s, `grep '\(a*\)\1b'` took 0.05 seconds on the Mac this course was written on; on one of 20,000, it took 11. The same pattern without the `\1` took less than a hundredth on both.

Backreferences belong to basic mode. The macOS and GNU `grep -E` accept `\1` too, but POSIX doesn't promise it, and in `sed` their natural home is the replacement, as the sed guide shows. Word boundaries vary as well: `grep` on both systems understands `\<`, `\>` and `\b`, but macOS `sed` only understands `[[:<:]]` and `[[:>:]]`. When the word is the whole pattern, `grep -w` does the job without any of this.

## Greedy by nature

A pattern can almost always match in more than one place and with more than one length, and two rules decide which stretch comes out. The first: the match that **starts furthest to the left** wins. The search tries the first position in the line, and moves right only if nothing matches there. The second: among those starting at the same place, **the longest** wins. POSIX asks for that even with alternatives:

```bash
echo abcd | grep -oE 'a|ab|abc'
```

Out comes `abc`, even though the `a` was written first. In Python and JavaScript it would be `a`: there, the first alternative that works is the one that counts. An expression copied from one language to another can change its result without any error.

Because of the second rule, a repetition grabs as much as it can. `user=.* ` means "from `user=` to the **last** space in the line that still lets the pattern match", not to the first one:

```bash
grep -o 'user=.* ' app.log | head -3
```

The way to stop at the first space is to keep the `.` from swallowing spaces: `[^ ]*`, "anything but a space". The same idea works for quotes (`"[^"]*"`), tags (`<[^>]*>`) and CSV fields (`[^,]*`):

```bash
echo '<b>one</b> and <b>two</b>' | grep -o '<b>.*</b>'
echo '<b>one</b> and <b>two</b>' | grep -o '<b>[^<]*</b>'
grep -o 'user=[^ ]*' app.log | head -3
```

One idea is enough to work out the result by hand: each repetition takes all it can and **gives back** one character at a time, until the rest of the pattern fits. `.*` runs to the end of the line and backs up four places so that `</b>` fits. `[^<]*` never reaches the second pair, because it stops at the first `<`. The programs take faster routes, but arrive at the same stretch:

```figure greedy-walk
The search step by step: .* runs to the end of the line and backs up only as far as it must, and [^<]* cannot get past the first <. Change the pattern and the line.
```

The same rule explains the strangest stumble with `*`. Zero times counts too, so `n*` matches the **empty string**, and there is an empty string at every position in the line. In `banana`, the search starts at the `b`, where there is no `n` at all, and that empty spot is already the leftmost match: `sed`, which replaces the matched stretch, puts the hyphen in front and leaves the `n`s alone. To require at least one, repeat the letter, `nn*`, or use the `+` of the extended grammar:

```bash
echo banana | sed 's/n*/-/'
echo banana | sed 's/nn*/-/'
echo banana | sed -E 's/n+/-/'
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
