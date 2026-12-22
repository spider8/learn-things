## sort: text order

`sort` reads every line, sorts them and prints them. With no options it compares lines as text, from the first character on, and `-r` reverses the order:

```bash
cut -d: -f1 users.txt | sort | paste -s -d' ' -
cut -d: -f1 users.txt | sort -r | paste -s -d' ' -
```

"As text" depends on the locale. With `en_US.UTF-8`, as here and on most Macs, upper and lower case stay together and accented letters sit near their plain versions. With `LC_ALL=C`, `sort` compares bytes: every uppercase letter comes before every lowercase one, and `é` goes to the end. Scripts that need the same order on every machine often pin `LC_ALL=C`:

```bash
printf 'eva\nAna\nbruno\nZoé\nana\n' | sort | paste -s -d' ' -
printf 'eva\nAna\nbruno\nZoé\nana\n' | LC_ALL=C sort | paste -s -d' ' -
```

## Numbers: -n and -h

In text order, `10` comes before `9`, because `1` comes before `9`. `-n` compares the number at the start of the line, sign and decimals included. The decimal separator is the one of the system's language: in a Terminal set to Portuguese or German, `1.5` isn't read as one and a half, and the order comes out wrong. `LC_ALL=C sort -n` fixes it:

```bash
printf '10\n9\n100\n2\n' | sort | paste -s -d' ' -
printf '10\n9\n100\n2\n' | sort -n | paste -s -d' ' -
```

`-h` understands the sizes that `du -h` and `ls -lh` print, with `K`, `M` and `G`. Both the macOS and GNU `sort` have `-h`; older systems don't.

```bash
printf '2K\n512\n1M\n30K\n' | sort -h | paste -s -d' ' -
```

## By column: -t and -k

`-k` picks the key, the part of the line `sort` compares, and `-t` says what separates the fields. Without `-t`, fields are separated by spaces. `-k4,4` is the key that starts and ends at field 4, and letters after it apply only to that key: `-k4,4nr` is "field 4, as a number, largest first". Here are the three sales with the most items:

```bash
tail -n +2 sales.csv | sort -t, -k4,4nr | head -3
```

The `,4` matters. `-k2` means "from field 2 **to the end of the line**", and a key like that swallows everything after it. With two keys, region and then quantity, the difference shows:

```bash
tail -n +2 sales.csv | sort -t, -k2,2 -k4,4nr | head -3
echo "----------"
tail -n +2 sales.csv | sort -t, -k2 -k4,4nr | head -3
```

In the first, the Midwest sales come out from the largest quantity to the smallest. In the second, the first key runs from the region to the price, so two sales only tie if they're equal from field 2 on, and the quantity is never consulted: they came out in product order. Always give the end of the key.

## No repeats, no case: -u and -f

`-u` prints each line only once. Here are the regions in the file, without the header:

```bash
tail -n +2 sales.csv | cut -d, -f2 | sort -u
```

`-f` ignores the difference between upper and lower case when comparing. Together with `-u`, it treats `South` and `south` as the same line and keeps one of them:

```bash
printf 'South\nsouth\nNorth\nSOUTH\n' | sort -u | paste -s -d' ' -
printf 'South\nsouth\nNorth\nSOUTH\n' | sort -f -u | paste -s -d' ' -
```

With `-k`, `-u` looks only at the key: `sort -t, -k2,2 -u` leaves one line per region.

## Stable and checked: -s and -c

When two lines tie on the key, `sort` breaks the tie by comparing the whole lines. `-s` turns that tie-break off and leaves tied lines in the order they arrived. That's what lets you sort in two passes: first by quantity, then by region, without losing the first pass's order inside each region:

```bash
tail -n +2 sales.csv | sort -t, -k4,4nr | sort -t, -k2,2 -s | head -4
```

Without `-s`, the second pass would break ties on the whole line, which starts with the date, and the quantity order would be lost. Here two keys in a single `sort` would also do; passes are for when the earlier order comes from another program.

`-c` doesn't sort: it checks whether the input is already in order. If it is, it says nothing and exits with 0; if not, it points at the first line out of place and exits with 1.

```bash,falha,erro:disorder
sort -c grades.txt && echo "grades.txt is in order"
sort -c users.txt
```

## uniq: only neighbours

`uniq` merges equal **neighbouring** lines into one. It doesn't remember what it has seen, so repeats separated by other lines get through. In the first lines of the log, `203.0.113.5` shows up twice in the output, because only two of its three occurrences were adjacent:

```bash
cut -d' ' -f1 access.log | head -6 | uniq
```

That's why `uniq` almost always comes after a `sort`, which puts equal lines side by side. `-c` puts in front of each line how many times it appeared:

```bash
cut -d' ' -f1 access.log | sort | uniq -c
```

The numbers come out right-aligned, with spaces in front, and the width changes between systems: 4 columns on macOS, 7 on GNU. `-d` prints only the lines that repeat, and `-u` only the ones that appear once. Here is the IP that visited only once, and the ones that came back:

```bash
cut -d' ' -f1 access.log | sort | uniq -u
echo "----------"
cut -d' ' -f1 access.log | sort | uniq -d
```

`-i` ignores case when comparing, and the line that stays is the first of each group:

```bash
printf 'ERROR\nerror\nError\nWARN\n' | uniq -ic
```

## The most frequent

Put the two together and you get the most used recipe on the command line: `sort | uniq -c | sort -rn | head`. Sort to group, count each group, sort by the count, largest first, and keep the top. Here are the site's most requested pages; click **Stages** and watch each step:

```bash
cut -d' ' -f7 access.log | sort | uniq -c | sort -rn | head -5
```

On ties, `sort -rn` falls back to the whole line, reversed too: `4 South` comes before `4 Northeast`. To break ties alphabetically, use two keys, the count as a reversed number and then the name:

```bash
tail -n +2 sales.csv | cut -d, -f2 | sort | uniq -c | sort -k1,1nr -k2,2
```

## Two lists: comm

`comm` compares two **sorted** lists and prints three columns: what's only in the first, what's only in the second and what's in both, separated by tabs. Here are the IPs that made a `POST` and the ones that got a 404:

```bash
grep '"POST' access.log | cut -d' ' -f1 | sort -u > post.txt
grep ' 404 ' access.log | cut -d' ' -f1 | sort -u > got404.txt
comm post.txt got404.txt
```

The options `-1`, `-2` and `-3` hide the column with that number. `-12` leaves only the third, what's in both; `-23` leaves only the first, what's only in the first:

```bash
#| grep '"POST' access.log | cut -d' ' -f1 | sort -u > post.txt
#| grep ' 404 ' access.log | cut -d' ' -f1 | sort -u > got404.txt
comm -12 post.txt got404.txt
echo "----------"
comm -23 post.txt got404.txt
```

## Cheat sheet

```cola
sort                               text order, by locale
LC_ALL=C sort                      byte order, the same on every machine
-r                                 reverse
-n                                 number at the start of the line
-h                                 sizes with K, M, G
-t, -k2,2                          key: field 2 only, comma-separated fields
-k4,4nr                            field 4, numeric, largest first
-k2,2 -k4,4nr                      two keys: the second breaks ties in the first
-u                                 one of each line (with -k, one per key)
-f                                 ignore case
-s                                 stable: ties keep their arrival order
-c                                 only check whether it's in order
uniq                               merge equal neighbouring lines
uniq -c                            with the count in front
uniq -d  uniq -u                   only repeated / only unique lines
uniq -i                            ignore case
sort | uniq -c | sort -rn | head   the N most frequent
comm a b                           only in a, only in b, in both (a and b sorted)
comm -12  comm -23                 in both / only in a
```
