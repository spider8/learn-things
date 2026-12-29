## tr: swapping characters

`tr` swaps characters, one for one: the first in the first list becomes the first in the second, the second becomes the second, and so on. It has no idea what a word or a line is, only characters:

```bash
head -2 poem.txt | tr 'aeiou' 'AEIOU'
```

That's why it can't turn one word into another. `tr house car` looks like it swaps `house` for `car`, and something else comes out. The tool that swaps words is `sed`, which has its own guide:

```bash
echo house | tr house car
echo house | sed 's/house/car/'
```

The `h` became `c` and the `o` became `a`, each by its position. The second list only has three letters, and when that happens `tr` repeats its last one, the `r`, until both are the same length: `u`, `s` and `e` all became `r`. If a letter shows up twice in the first list, the last position counts.

```figure tr-map
tr swaps letter by letter, by position in the two lists. When the second runs out, its last letter repeats. Change the command, or what comes in.
```

An everyday use is turning a separator into line breaks, so each item lands on its own line. `PATH`, for example, is a list separated by `:`:

```bash
echo "$PATH" | tr ':' '\n'
```

Unlike nearly every command in the other guides, `tr` doesn't take a file name: it reads **only** standard input. Give it an extra name and it complains and shows its usage. Feed the file with `<`, as in the redirection chapter:

```bash,falha,erro:usage
tr '[:lower:]' '[:upper:]' < grades.txt | head -2
tr '[:lower:]' '[:upper:]' grades.txt
```

## Classes, accents and the locale

Besides ranges like `a-z`, `tr` understands the POSIX classes from the regular expressions guide: `'[:lower:]' '[:upper:]'` turns lowercase into uppercase. On macOS, with a UTF-8 locale, the classes include accented letters, and you can even swap one accented letter for another:

```bash
echo 'Café, résumé, naïve' | tr '[:lower:]' '[:upper:]'
echo 'Café, résumé, naïve' | tr 'éï' 'ei'
```

GNU `tr`, on Linux, works on bytes. There, `[:upper:]` doesn't reach `é`, and an accented letter in a list turns into two loose bytes, with odd results. In a script that has to run on both systems, don't count on `tr` to handle accents.

## Deleting and squeezing: -d and -s

`-d` deletes the characters in the list. Without the punctuation, the poem is left with only letters and spaces:

```bash
head -4 poem.txt | tr -d '[:punct:]'
```

The handiest use of `-d` is a file that came from Windows, where each line ends in `\r\n` instead of just `\n`. The leftover `\r` breaks comparisons and shows up as `^M` in `cat -v`:

```bash
printf 'ana\r\nbruno\r\n' > windows.txt
cat -v windows.txt
tr -d '\r' < windows.txt | cat -v
```

`-s` squeezes repeats: each run of a character from the list becomes a single one. `tr -s ' '` merges spaces, as in the columns guide, and `tr -s '\n'` merges line breaks, which makes the empty lines disappear:

```bash
tr -s '\n' < poem.txt | head -6
```

## The complement: one word per line

`-c` uses the complement of the first list: everything that is **not** in it. With `-cs '[:alpha:]' '\n'`, every run of characters that aren't letters becomes a single line break, and the text comes out one word per line:

```bash
head -2 poem.txt | tr -cs '[:alpha:]' '\n'
```

The apostrophe isn't a letter either, so `I've` becomes two words. To keep it, add it to the list: `"[:alpha:]'"`.

## wc: counting

`wc` counts lines, words and bytes, in that order. `-l`, `-w` and `-c` pick what to show, and `-m` counts characters instead of bytes, which matters with accents:

```bash
wc poem.txt
wc -l -w poem.txt
wc -c poem.txt
wc -m poem.txt
```

`-l` counts line breaks, not lines. If the last line of a file doesn't end in `\n`, it doesn't make the count.

macOS `wc` right-aligns the numbers, with spaces in front, even when the file comes through `<` and the name goes away. In a variable, the spaces come along. Arithmetic with `$(( ))` gives back just the number, and `grep -c` from the grep guide counts lines with no spaces at all:

```bash
n=$(wc -l < poem.txt)
echo "[$n]"
echo "[$((n))]"
```

## head: the beginning

`head` prints the first lines, 10 unless you say how many. `-n 3` is three; the short form `head -3` works too. `-c` counts bytes instead of lines:

```bash
head -n 3 app.log
head -c 20 poem.txt
echo
```

GNU `head` takes a negative number, `head -n -2`, for "all but the last two". The macOS one doesn't and complains about an `illegal line count`.

## tail: the end, and skipping the start

`tail` prints the last lines. With a `+` in front of the number, the meaning changes: `tail -n +2` is "from line 2 to the end", the standard way to skip a CSV header:

```bash
tail -n 3 app.log
echo "----------"
tail -n +2 sales.csv | head -3
```

On a server you'll see a lot of `tail -f app.log`: it prints the end of the file and keeps waiting for new lines, until you press Control-C. Here in the app, which runs each example and waits for it to finish, that doesn't work.

## Lines in the middle

To get lines 5 to 7, combine the two: `head -n 7` keeps the first seven, and `tail -n 3` keeps the last three of those. Or start at line 5 with `tail -n +5` and keep three. As long as the range fits in the file, both ways give the same result:

```bash
head -n 7 app.log | tail -n 3
echo "----------"
tail -n +5 app.log | head -n 3
```

When the end of the range goes past the last line, they part ways. `app.log` has 23 lines. Ask for 5 to 25, and `head -n 25` lets the whole file through, while `tail -n 21` counts 21 lines from the end: the first one out is line 3, not line 5. Neither form complains:

```bash
echo "$(head -n 25 app.log | tail -n 21 | wc -l) lines with head first"
echo "$(tail -n +5 app.log | head -n 21 | wc -l) lines with tail first"
```

```figure line-range
tail drops the start, head cuts the end. When B goes past the last line, the two forms stop being the same.
```

Prefer the second one, which always starts in the right place. For lines A to B, it is `tail -n +A | head -n $((B - A + 1))`. `sed` does the same with `sed -n '5,7p' app.log`, as the sed guide shows.

## The most frequent words

Put this guide together with the `sort` and `uniq` one and you get the word count of the poem: one word per line, everything lowercase, sort, count, sort by the count and keep the top ten. Click **Stages** to watch the text turn into a table:

```bash
tr -cs '[:alpha:]' '\n' < poem.txt | tr '[:upper:]' '[:lower:]' | sort | uniq -c | sort -k1,1nr -k2,2 | head -10
```

## Cheat sheet

```cola
tr 'abc' 'xyz' < file        swap a for x, b for y, c for z
tr ':' '\n'                  one item per line
tr '[:lower:]' '[:upper:]'   lowercase to uppercase
tr -d '\r'                   delete characters (here, the Windows line ending)
tr -s ' '                    squeeze repeats
tr -cs '[:alpha:]' '\n'      one word per line
wc file                      lines, words and bytes
wc -l  wc -w  wc -c  wc -m   only lines / words / bytes / characters
$(( $(wc -l < file) ))       the number without the macOS spaces
head -n 5                    the first 5 lines
head -c 20                   the first 20 bytes
tail -n 5                    the last 5 lines
tail -n +2                   from line 2 to the end (skips the header)
tail -f                      follow a growing file (Control-C to stop)
tail -n +A | head -n K       K lines starting at line A
```
