## How to build a pipeline

Each guide showed one tool. Here they work together: every section is a real question about the course files, answered with a pipeline. None of them is written in one go. You start from the answer, not from the command: decide what **one line** of the result is, an IP, an hour, a region, and make each stage bring the data closer to that.

The question in this example is which IPs get the most errors from the site, with a status of 400 or more. One line of the result is an IP and a count. The first step is to filter, so everything after it works on fewer lines. The `head` at the end is only there to check, and goes away in the next step:

```bash
awk '$9 >= 400' access.log | head -3
```

That's 10 lines out of 40. Now throw away whatever decides nothing and keep the column the answer needs. The same `awk` that filters can pick the field:

```bash
awk '$9 >= 400 { print $1 }' access.log | head -3
```

Out came one line per error, and the answer calls for one line per IP. For `uniq -c` to count, equal lines have to be neighbours, and only here does `sort` come in. Sorting early is expensive for nothing, because it reads the whole input before letting the first line go:

```bash
awk '$9 >= 400 { print $1 }' access.log | sort | uniq -c
```

The answer is on screen already, out of order. Before going on, check the sum: 1 + 2 + 2 + 1 + 4 is 10, the same 10 lines the filter let through. The last step orders by the count and cuts:

```bash
awk '$9 >= 400 { print $1 }' access.log | sort | uniq -c | sort -rn | head -3
```

Run it at every `|` before adding the next one. A mistake in the second stage still gives a result that looks right in the fifth, and by then it's much harder to find where it got in. The **Stages** button does this for the examples: it shows how many lines went into and came out of each command, and crosses out the ones left behind. Use it on every recipe from here on.

## The five IPs with the most requests

The first question is who hits the site most. `cut` keeps the IP, the first `sort` brings equal ones together, `uniq -c` counts each group, `sort -rn` puts the largest counts on top and `head` stops at the first five:

```bash
cut -d' ' -f1 access.log | sort | uniq -c | sort -rn | head -5
```

## Status codes per hour

The access log date looks like `[12/Dec/2026:10:01:15`, and the hour sits at positions 14 and 15. `awk`'s `substr` cuts out the hour, `$9` is the status code, and `sort | uniq -c` counts each pair:

```bash
awk '{ print substr($4, 14, 2) "h", $9 }' access.log | sort | uniq -c
```

This log covers a single hour. For ten-minute slots, change the cut to `substr($4, 14, 4) "0"`, which takes `10:0`, `10:1`... and adds a zero.

## The pages that return 404

`awk` filters on the status and prints only the path, `sort | uniq -c` counts and `sort -rn` puts the most requested first. These are the broken links that hurt the most:

```bash
awk '$9 == 404 { print $7 }' access.log | sort | uniq -c | sort -rn
```

## Total sales per region, formatted

`awk` skips the header, adds quantity times price into each region's slot in the array and prints with `printf`, region on the left and total with two decimals on the right. `sort -k2,2nr` orders by the total, largest first:

```bash
awk -F, 'NR > 1 { t[$2] += $4 * $5 } END { for (r in t) printf "%-14s %9.2f\n", r, t[r] }' sales.csv | sort -k2,2nr
```

## The biggest sale

The value of a sale isn't in any column: it's quantity times price. `awk` works it out and puts it at the front of the line, `sort -rn` orders by it, and `head -1` keeps the largest:

```bash
awk -F, 'NR > 1 { printf "%.2f %s\n", $4 * $5, $0 }' sales.csv | sort -rn | head -1
```

Putting the sort key in front, sorting and then dropping the key is a trick that works for any ordering that needs arithmetic.

## Users with bash as their shell

The shell is the last field of the users file. `grep` with `$` requires the line to end in `:/bin/bash`, which leaves out an imaginary `/bin/bash5`, and `cut` keeps the login:

```bash
grep ':/bin/bash$' users.txt | cut -d: -f1
```

## Duplicate keys in a config file

When the same key shows up twice, only one of them counts, and which one depends on the program. The copy in the example gets a second `port` at the end. `grep -v` drops the comments, `sed` deletes blank lines and everything from the `=` on, and `sort | uniq -d` shows only the keys that appear more than once:

```bash
cp server.conf copy.conf
echo 'port = 9090' >> copy.conf
grep -v '^#' copy.conf | sed '/^$/d; s/ *=.*//' | sort | uniq -d
```

## The most frequent words

The first `tr` turns everything that isn't a letter into a line break, and `-s` squeezes repeated breaks: out comes one word per line. The second makes everything lowercase, so `The` and `the` count together. The rest is the usual counting recipe:

```bash
tr -cs '[:alpha:]' '\n' < poem.txt | tr '[:upper:]' '[:lower:]' | sort | uniq -c | sort -rn | head -5
```

## Joining two files on a key

`managers.csv`, created in the example, says who looks after each region. `awk` adds up the units sold per region, `sort` puts the output in the order `join` needs, and `join -t,` merges the lines from both sources that share a region. The `-` in place of the first file is standard input:

```bash
printf 'Midwest,Paula\nNorth,Ian\nNortheast,Ray\nSouth,Helen\nSoutheast,Mark\n' > managers.csv
awk -F, 'NR > 1 { q[$2] += $4 } END { for (r in q) print r "," q[r] }' sales.csv | sort | join -t, - managers.csv
```

## A CSV from the log

A spreadsheet opens CSV, not logs. `BEGIN` writes the header, `sub` strips the quote stuck to the method (`"GET`), and `print` joins the fields with commas. `head` only shortens the output here; without it, the whole CSV comes out, ready for a `> requests.csv`:

```bash
awk 'BEGIN { print "ip,method,path,status" } { sub(/^"/, "", $6); print $1 "," $6 "," $7 "," $9 }' access.log | head -4
```

## Repeated lines

`sort | uniq -d` prints once each line that appears more than once. To just find out whether there are any, `grep -q .` answers with its exit status, and `if` decides. In the second part, the question is about part of the line: which IPs asked for the same page more than once. `awk` keeps the IP and the path, and the rest finds the repeated pairs:

```bash
if sort sales.csv | uniq -d | grep -q .; then
  echo "sales.csv has repeated lines"
else
  echo "sales.csv has no repeated lines"
fi
awk '{ print $1, $7 }' access.log | sort | uniq -d | head -3
```

## A one-line report

For a chat message, a window title or a log line, sometimes the summary has to fit on a single line. `awk` takes the level, `sort | uniq -c` counts, the second `awk` writes each pair as `LEVEL=n`, and `paste -sd' ' -` joins all the lines into one, separated by spaces:

```bash
awk '{ print $3 }' app.log | sort | uniq -c | awk '{ print $2 "=" $1 }' | paste -sd' ' -
```

## Cheat sheet

```cola
cut | sort | uniq -c | sort -rn | head     the N most frequent
awk '{ print substr($4, 14, 2) }'          part of a field
awk '$9 == 404 { print $7 }'               filter and pick the column
awk '{ t[$1] += $2 } END { ... }' | sort   sum by group
awk '{ print key, $0 }' | sort | head      sort by a computed value
grep 'end$' | cut -d: -f1                  filter on the ending, take the field
sed 's/ *=.*//' | sort | uniq -d           duplicate keys
tr -cs '[:alpha:]' '\n'                    one word per line
sort | join -t, - other.csv                join on the key
awk 'BEGIN { print "hdr" } { ... }'        CSV with a header
sort | uniq -d | grep -q .                 any repeated lines?
... | paste -sd' ' -                       all on one line
```
