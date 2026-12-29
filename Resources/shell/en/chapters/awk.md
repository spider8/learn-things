## Pattern and action

`awk` reads its input one line at a time, like `grep` and `sed`, but it also splits every line into fields. An `awk` program is a list of rules shaped `pattern { action }`: for each line, every rule whose pattern matches runs its action. With no pattern, the action runs on every line. With no action, the matching line is printed whole.

The program always goes in single quotes. Inside it, `$1` is the first field of the line, not a shell argument:

```bash
awk '{ print $1 }' grades.txt
awk '/ERROR/' app.log
awk '/ERROR/ { print $2, $4 }' app.log
```

The first line prints only the names. The second is a `grep`: a pattern with no action. The third puts them together and prints the time and the user of the error lines. The comma in `print` separates the values with a space in the output.

## Fields: $1, $NF, NF and NR

Unless told otherwise, `awk` splits fields on spaces and tabs, however many there are, and ignores the ones at the start of the line. That solves the problem `cut` has with repeated spaces, from the columns guide.

`NF` is the number of fields on the line, and `$NF` is the last field. `NR` is the line number (*number of records*). `$(NF-1)` is the next to last:

```bash
awk '{ print NR, $1, $NF }' grades.txt
awk '{ print $(NF-1), $NF }' access.log | head -3
```

`NF` measures lines, too. Here, how many words each line of the poem has and how many lines have each length; blank lines have 0 fields:

```bash
awk '{ print NF }' poem.txt | sort -n | uniq -c
```

## Other separators: -F and OFS

`-F` changes the input separator, also called `FS`. For the CSV it's the comma; for the users file, the colon. `OFS` is the output separator, what the comma in `print` puts between values, and you pass it with `-v`:

```bash
awk -F, '{ print $2, $3 }' sales.csv | head -3
awk -F: -v OFS=' -> ' '{ print $1, $NF }' users.txt | head -3
```

One detail catches everybody: `print` on its own prints the line as it came in, without using `OFS`. `awk` only rebuilds the line with the new separator when some field changes. The trick is `$1 = $1`, which changes nothing but forces the rebuild:

```bash
awk -F, -v OFS=';' '{ print }' sales.csv | head -2
awk -F, -v OFS=';' '{ $1 = $1; print }' sales.csv | head -2
```

Two more rules hide in there. Reading a field that doesn't exist gives an empty text, with no error and no change to `NF`. Writing to a field past the last one creates the missing ones in between, empty, and `NF` grows:

```figure awk-fields
The line and its fields. $0 is rebuilt with OFS only when some field changes. Change the field number, and read it or write to it.
```

## print and printf

`print` is for everyday use. `printf` is the same `printf` as in the shell, with the format first and the values after it, separated by commas. It doesn't add the line break on its own: the `\n` goes in the format. With it, each student's average comes out with one decimal place, lined up:

```bash
awk '{ printf "%-6s %5.1f\n", $1, ($2 + $3 + $4) / 3 }' grades.txt
```

`%-6s` is text 6 positions wide, aligned left; `%5.1f`, a number 5 positions wide with one digit after the point. Arithmetic in `awk` already handles decimals, without the limits of the shell's `$(( ))`.

There's a trap outside the app, which runs scripts with the English locale: in a Terminal set to Portuguese or German, macOS `awk` expects a comma before the decimals. It reads `18.90` as 18 and carries on, with no error and the wrong result. `LC_ALL=C awk ...` makes the point work.

## Filtering lines: regexes and conditions

The pattern can be a regex, as in `grep`, or any condition: comparisons with `==`, `!=`, `<`, `>=`, combined with `&&`, `||` and `!`. `~` checks whether a field matches a regex, and `!~` whether it doesn't. `awk` regexes are extended ones, like `grep -E`; in macOS `awk`, intervals such as `{3}` work, but older `awk`s, like the mawk on some Linux distributions, treated them as plain text:

```bash
awk -F, '$2 == "South"' sales.csv
awk '$9 >= 400 { print $9, $7 }' access.log | sort | uniq -c
awk -F: '$NF ~ /bash$/ { print $1 }' users.txt
```

The CSV header sets a trap. `awk` compares as numbers only when both sides are numbers; if one of them is text, it compares character by character. A field is a number if it looks like one, and `quantity` doesn't, so `"quantity" >= "40"` is true because `q` sorts after `4`. The header shows up among the big sales. `NR > 1` skips the first line:

```bash
awk -F, '$4 >= 40' sales.csv
echo "=========="
awk -F, 'NR > 1 && $4 >= 40' sales.csv
```

The "looks like a number" rule holds for what came from the input: fields, the parts of a `split`, the value of a `-v`. Text written in quotes in the program is always text, and so is whatever comes out of `substr`, even if it is all digits. Character by character, `10` comes before `9`, because `1` comes before `9`. Add 0 to turn text into a number:

```bash
printf '10\n9\n' | awk '$1 > "5"'
echo "=========="
printf 't=10\nt=9\n' | awk '{ t = substr($1, 3) } t > max { max = t } END { print max }'
printf 't=10\nt=9\n' | awk '{ t = substr($1, 3) + 0 } t > max { max = t } END { print max }'
```

The first command loses the 10, and the second says the larger of the two is 9. Only the last one gets it right.

## BEGIN and END: totals, averages and maximums

`BEGIN` is a pattern that matches before the first line, and `END`, after the last one. In between, the rules accumulate; in `END`, the result comes out. `awk` variables don't need to be created: they start out empty, and in arithmetic they count as 0.

Total sales is the sum of quantity times price, without the header. The average of the first grades divides the sum by `NR`, which in `END` holds the number of lines read:

```bash
awk -F, 'NR > 1 { total += $4 * $5 } END { printf "%.2f\n", total }' sales.csv
awk '{ sum += $2 } END { print sum / NR }' grades.txt
```

The maximum keeps the largest value seen so far and the line it was on:

```bash
awk -F, 'NR > 1 && $4 > max { max = $4; line = $0 } END { print line }' sales.csv
```

Since `max` starts out empty, which counts as 0, this only works with positive values. To allow negatives, start from the first value: `NR == 2 || $4 > max`.

## Counting and summing by group: arrays

An `awk` array is indexed by text: `total["South"]`. That makes it a counter per group. Each line adds to the group of its region, and in `END` a `for (r in total)` walks through every key:

```bash
awk -F, 'NR > 1 { total[$2] += $4 * $5 } END { for (r in total) printf "%s %.2f\n", r, total[r] }' sales.csv | sort
```

A line comes in, adds to its group and is forgotten. What stays in memory is one value per key, not the file: a log of 10 million lines with 200 different IPs takes up 200 slots. That is the difference from `sort | uniq -c`, which has to sort every line before counting the first one.

```figure awk-accumulate
Each line falls into its region's bucket. By END only the buckets are left, in no order: that is why sort comes next.
```

`for ... in` guarantees no order at all. Look at the **Stages**: before `sort`, the regions come out shuffled. That's why the result almost always goes through a `sort` at the end. The same recipe gives the bytes sent to each IP, largest first:

```bash
awk '{ bytes[$1] += $NF } END { for (ip in bytes) print bytes[ip], ip }' access.log | sort -rn
```

Counting is adding 1: `n[$3]++` counts the sales of each product. `length(n)` tells how many keys the array has; macOS `awk` and gawk accept it, but older `awk`s don't. `if (key in n)` checks whether a key exists without creating it.

A full report puts it all together: the header, the sorted rows and the grand total. `print ... | "command"` sends `awk`'s output to another program, and `close` waits for it to finish before printing the last line:

```bash
awk -F, '
NR > 1 { total[$2] += $4 * $5; overall += $4 * $5 }
END {
  printf "%-14s %10s\n", "region", "total"
  order = "sort -k2,2nr"
  for (r in total) printf "%-14s %10.2f\n", r, total[r] | order
  close(order)
  printf "%-14s %10.2f\n", "overall", overall
}' sales.csv
```

## Shell variables: -v

The program is in single quotes, so the shell doesn't replace `$region` with its value: `awk` gets `$region` exactly as written. In the example, inside `awk`'s double quotes, it's just text, and no region is called `$region`. Nothing fails; nothing comes out either. The right way is `-v name=value`, which creates an `awk` variable before it starts. Only backslashes change on the way in: `-v` reads `\t` as a tab, and `\\` as a single backslash:

```bash
region=South
awk -F, '$2 == "$region" { print $3, $4 }' sales.csv
echo "=========="
awk -F, -v r="$region" '$2 == r { print $3, $4 }' sales.csv
```

Closing the quotes in the middle so the shell expands it (`'$2 == "'"$region"'"'`) works, but it breaks when the value has quotes in it and it's hard to read.

## Text functions

`length(s)` gives the length, `substr(s, start, n)` cuts out a piece (counting from 1), `tolower` and `toupper` change the case, and `index(s, t)` tells where `t` starts inside `s` (0 if it isn't there). On the second line, `index` works as the pattern, since 0 is false, and out comes the first word of field 4, the full name, when it has more than one:

```bash
awk '{ print toupper(substr($1, 1, 1)) substr($1, 2), length($1) }' grades.txt
awk -F: 'index($4, " ") { print substr($4, 1, index($4, " ") - 1) }' users.txt | head -4
```

`split(s, parts, sep)` breaks text into an array and returns how many parts it made. `sub(regex, replacement, target)` replaces the first match, like `sed`'s `s`, and `gsub` replaces all of them; without the target, they work on `$0`. Here, the hour and minute of each request, taken from the date, and the dots in some text swapped for slashes:

```bash
awk '{ split($4, t, ":"); print t[2] ":" t[3] }' access.log | sort | uniq -c | head -3
echo 'a.b.c' | awk '{ n = gsub(/\./, "/"); print n, $0 }'
```

`match(s, regex)` looks for the regex and stores where it starts in `RSTART` and its length in `RLENGTH`. With `substr`, it pulls just the number out of `took=120ms`, and `sort` finds the three slowest requests:

```bash
awk 'match($0, /took=[0-9]+/) { print substr($0, RSTART + 5, RLENGTH - 5) }' app.log | sort -n | tail -3
```

macOS `awk` (version 20200816) counts bytes, not letters: the `length` of a word with an accent comes out larger, and `substr` can cut a letter in half. gawk, GNU awk, counts letters and has extra functions, such as `gensub` and `strftime`, which here give `calling undefined function`. There's also `getline`, which reads one more line on its own; you'll rarely need it.

```bash
echo 'café' | awk '{ print length($0) }'
```

## Cheat sheet

```cola
awk '{ print $1 }' file             first field of each line
awk '/re/' file                     lines that match (like grep)
pattern { action }                  the action runs on matching lines
$1 .. $NF  $0                       fields, last field, the whole line
NF  NR                              number of fields, line number
-F,  -F:                            input separator (FS)
-v OFS=';'  $1 = $1                 output separator and rebuilding the line
print a, b                          values separated by OFS
printf "%-6s %5.1f\n", a, b         formatted output, no automatic \n
$3 > 10  $2 == "South"  $1 ~ /re/   conditions as patterns
NR > 1                              skip the header
substr($1, 3) + 0                   turn text into a number
BEGIN { }  END { }                  before the first and after the last line
sum += $4                           variables start out empty (0)
n[$2]++  t[$2] += $4                count and sum by group
for (k in t) ... | sort             the for order isn't guaranteed
-v name="$var"                      pass in a shell variable
length  substr  index  tolower      text functions
split  sub  gsub  match             split, replace, search
```
