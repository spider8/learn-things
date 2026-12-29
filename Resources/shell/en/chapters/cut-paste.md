## Fields: cut -d and -f

`cut` splits each line into pieces and prints only the ones you ask for. `-d` says which character separates the fields, and `-f` which fields to print. Without `-d`, the separator is a tab. The region of each sale is field 2 of the CSV:

```bash
cut -d, -f2 sales.csv | head -4
```

`-f` takes lists and ranges: `-f1,3` is fields 1 and 3, `-f2-4` is 2 through 4, `-f3-` is 3 to the end. In the users file the separator is `:`, and the login and the shell are the first and last fields:

```bash
cut -d, -f1,3 sales.csv | head -3
cut -d, -f2-4 sales.csv | head -3
cut -d: -f1,6 users.txt | head -3
```

Fields always come out in file order, not in the order you asked for. `-f3,1` is the same as `-f1,3`. To swap columns around, `awk` is the tool, as its guide shows.

```bash
cut -d, -f3,1 sales.csv | head -3
```

`cut` knows nothing about CSV quotes: in `"Smith, Ann",30`, the comma inside the quotes separates too, and every field after it shifts by one. `awk -F,` and `read` with `IFS=,` have the same limit. They are fine for simple files, like the ones in this course; for a CSV with quotes, use a program that really parses CSV.

A line without the separator comes out whole, as if it were a single field. In a config file, comments and blank lines go straight through. `-s` drops the lines that don't have the separator:

```bash
cut -d= -f2 server.conf | head -5
echo "----------"
cut -s -d= -f2 server.conf
```

The space left before each value came from the file, which uses ` = ` with spaces. `cut` trims nothing: it cuts exactly at the character you gave it.

## Characters: cut -c

When the data always sits at the same position, like the date and time at the start of every `app.log` line, you can cut by position. `-c12-13` is the 12th and 13th characters, the hour. Add the `sort | uniq -c` from the next guide and you get how many lines the log has per hour:

```bash
cut -c12-13 app.log | sort | uniq -c
```

On macOS, with a UTF-8 locale, `-c` counts letters, and an accented letter counts as one. GNU `cut`, on Linux, counts bytes with `-c`, and an `é` counts as two: lines with accents come out shorter, sometimes with a letter split in half.

```bash
cut -c1-12 poem.txt | head -4
```

## Repeated separators

To `cut`, every separator marks a field, even when two come in a row: between them sits an empty field. In `access.log` the fields are separated by a single space, and `cut -d' '` works fine. The output of `uniq -c`, though, lines the numbers up with leading spaces, and then `cut` gets lost:

```bash
tail -n +2 sales.csv | cut -d, -f2 | sort | uniq -c > regions.txt
cut -d' ' -f2 regions.txt
```

Out came empty lines: there are three spaces before the `3`, and field 2 is the empty one between the first and the second. `tr -s ' '` squeezes each run of spaces into one. A single space is left at the start, so the region name is field 3:

```bash
#| tail -n +2 sales.csv | cut -d, -f2 | sort | uniq -c > regions.txt
tr -s ' ' < regions.txt | cut -d' ' -f3
```

`awk` does this with no arithmetic at all, because it splits fields on any run of spaces and ignores the leading ones: `awk '{print $2}' regions.txt`. For columns lined up with spaces, it's the right tool. The width `uniq -c` uses also changes between systems (GNU pads to 7 columns, macOS to 4), one more reason not to count spaces.

```figure cut-fields
For cut, two spaces in a row have an empty field between them. awk treats the whole run as one separator. Change how the line is split, the field and the line itself.
```

## Side by side: paste

`paste` does the opposite of `cut`: it joins line 1 of each file into one line, then line 2, and so on, with a tab in between. `-d` swaps the tab for another separator:

```bash
cut -d: -f1 users.txt > logins.txt
cut -d: -f6 users.txt > shells.txt
paste -d' ' logins.txt shells.txt | head -4
```

With the process substitution from the redirection chapter, you don't even need the files: `paste -d' ' <(cut -d: -f1 users.txt) <(cut -d: -f6 users.txt)` gives the same result.

## Many lines into one: paste -s

`-s` flips the direction: instead of joining files side by side, it joins all the lines of a file into one. A `-` in place of the name means "standard input". It's the classic way to turn a column into a list:

```bash
cut -d: -f1 users.txt | paste -s -d, -
```

With `+` as the separator, the list becomes a sum, and `bc`, the command-line calculator, works it out. Here is the total number of items sold:

```bash
tail -n +2 sales.csv | cut -d, -f4 | paste -s -d+ - | bc
```

Each `-` also counts as a file, and they all read from the same input. With `paste - - -`, the first takes line 1, the second line 2, the third line 3, and the cycle starts over: lines come out three at a time.

```bash
cut -d: -f1 users.txt | paste - - -
```

## An aligned CSV: column -t

To read a CSV on screen, `column -t` lines up the columns. `-s,` says the separator is a comma:

```bash
head -6 sales.csv | column -t -s,
```

The macOS `column` merges neighbouring separators: with an empty field, as in `a,,c`, the rest of the line shifts one column to the left. Use it for looking, not for processing.

## Joining on a key: join

`join` joins two files on their first column, like a database `JOIN`: for every key present in both, it prints the key, the rest of the line from the first file and the rest of the line from the second. It requires both files to be **sorted** by the key, and without that the matches simply don't happen:

```bash
printf 'eva Austin\nana Boston\ncarla Denver\nbruno Miami\n' > cities.txt
join grades.txt cities.txt
```

Only `eva` came out, without any warning. `grades.txt` is in order, but `cities.txt` isn't.

`join` reads both files at once, holding one line from each, and compares the two keys. If they are equal, it prints and moves on in both. If not, it drops the smaller one and moves on in that file only: when everything is sorted, a key smaller than the one on the other side can no longer turn up there. Out of order that reasoning is wrong, and the key it dropped was just ahead.

```figure join-merge
join walks one pointer down each list and never goes back. Out of order, it goes past the keys without meeting them. Turn the sort on and compare.
```

That's what makes it cheap: it reads each file once and keeps only the lines it is comparing, however big the two are. The real work goes to the `sort` that comes before. The `-` reads the second file from standard input. GNU `join` at least warns when the input is out of order; the macOS one stays quiet.

```bash
#| printf 'eva Austin\nana Boston\ncarla Denver\nbruno Miami\n' > cities.txt
sort cities.txt | join grades.txt -
```

`davi` and `fabio` were left out because they have no city. `-a 1` keeps the lines of the first file that have no match, and `-v 1` shows only those. And when a key repeats on both sides, every combination comes out: two `ana` lines in each file make four.

```bash
#| printf 'eva Austin\nana Boston\ncarla Denver\nbruno Miami\n' > cities.txt
sort cities.txt | join -v 1 grades.txt -
```

`-t` picks the separator and `-o` picks the output columns, in `file.field` form. Here are the login, the home folder and the role of each person on the list:

```bash
printf 'ana:admin\ncarla:dev\n' > roles.txt
join -t: -o 1.1,1.5,2.2 <(sort users.txt) roles.txt
```

## The last field: rev

`cut` counts fields from the start. When the number of fields varies and you want the last one, like the file name at the end of a path, reverse the line with `rev`, take the first field and reverse it back. In **Stages**, watch the text run backwards halfway through:

```bash
cut -d: -f5 users.txt | rev | cut -d/ -f1 | rev
```

## Cheat sheet

```cola
cut -d, -f2           field 2, comma-separated
-f1,3  -f2-4  -f3-    list, range, 3 to the end
-s                    drop lines without the separator
cut -c1-10            characters 1 to 10
tr -s ' ' | cut       for repeated separators
paste a b             join lines of a and b, with a tab
paste -d' ' a b       with another separator
paste -s -d, -        all lines into one
paste - - -           three lines at a time
column -t -s,         show a CSV aligned
join a b              join on column 1 (a and b sorted)
join -t: -o 1.1,2.2   separator and output columns
join -1 2 -2 1        key in field 2 of a and field 1 of b
join -a 1  -v 1       also, or only, the lines of a with no match
rev | cut -f1 | rev   the last field
```
