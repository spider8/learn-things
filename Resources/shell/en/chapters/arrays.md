## A list in one variable

A regular variable holds one piece of text. An **array** holds a list of them, each in its own slot, and each item stays whole, spaces and all. You create the list in parentheses and read an item by its index, starting at zero:

```bash
fruits=(apple banana "passion fruit")
echo "first: ${fruits[0]}"
echo "third: ${fruits[2]}"
echo "how many: ${#fruits[@]}"
echo "no index: $fruits"
```

The braces are required: `$fruits[0]` would be the first item followed by the text `[0]`. And the bare name, `$fruits`, is only the first item, a common mistake when an array lands where a regular variable was expected.

## "${a[@]}" and ${a[*]}

To use the whole list, the two forms are the same as in the chapter on arguments, and they behave the same way. `"${fruits[@]}"`, in quotes, becomes one argument per item, untouched. Without quotes, the items go through word splitting. `"${fruits[*]}"` joins everything into one piece of text:

```bash
fruits=(apple banana "passion fruit")
printf '[%s]\n' "${fruits[@]}"
echo ---
printf '[%s]\n' ${fruits[@]}
echo ---
printf '[%s]\n' "${fruits[*]}"
```

So a loop over an array is the same loop as over the arguments:

```bash
fruits=(apple banana "passion fruit")
for fruit in "${fruits[@]}"; do
  echo "I like $fruit."
done
```

The resemblance is no accident: the script's arguments are the array bash creates on its own. `list=("$@")` copies the arguments into an array of yours, and the copy does not change when you use `shift` or `set --`.

## Changing the list

`+=( )` appends items to the end, and `a[i]=value` replaces one. `unset 'a[i]'` deletes one without renumbering the rest: bash array indexes can have gaps, and `"${!a[@]}"` lists the ones that exist.

```bash
queue=(ana bruno)
queue+=(carla davi)
queue[1]=BRUNO
echo "${queue[*]} (${#queue[@]})"
unset 'queue[0]'
echo "${queue[*]} (${#queue[@]})"
echo "indexes: ${!queue[*]}"
```

The quotes in `unset 'queue[0]'` keep `[0]` from being read as a glob, in case there is a file called `queue0`.

A slice of the list uses the same syntax as a slice of text from the chapter on expansions, `${a[@]:start:length}`, counting in items:

```bash
week=(sun mon tue wed thu fri sat)
echo "${week[@]:1:5}"
echo "${week[@]:5}"
echo "last: ${week[${#week[@]}-1]}"
for i in "${!week[@]}"; do
  printf '%s=%s ' "$i" "${week[$i]}"
done
echo
```

From bash 4.3 on, `${week[-1]}` is the last item. In 3.2, a negative index gives `bad array subscript`; the arithmetic with `${#week[@]}-1` works everywhere, as long as the list has no gaps. After an `unset`, use `${week[@]: -1}`, with the space before the `-`: it takes the last item that exists. To get back to a list with no gaps, rebuild the array from its items: `queue=("${queue[@]}")` renumbers everything from zero.

```figure array-cells
The array's cells after each command. unset leaves a gap, and the length no longer tells you which cell is last.
```

## Arrays from a command

There are three ways to turn a command's output into an array, each for a different case. For a single line split into fields, `read -a` puts each field in an item; with `IFS=,`, the fields of a CSV:

```bash
IFS=, read -r -a columns < sales.csv
echo "${#columns[@]} columns: ${columns[*]}"
echo "the fourth is ${columns[3]}"
```

For many lines, one item per line, the safe way is the `while read` from the chapter on loops, appending each line to the array:

```bash
sales=()
while IFS= read -r line; do
  sales+=("$line")
done < <(grep ,South, sales.csv)
echo "${#sales[@]} sales in the South"
echo "the first: ${sales[0]}"
```

The shortcut is splitting the output on newlines, changing `IFS` only for the assignment. `$'\n'`, from the chapter on variables, is a newline written as text. It works, but each line still goes through globbing: a line with a `*` turns into file names. Use it when you know the data:

```bash
IFS=$'\n'
names=($(cut -d: -f4 users.txt))
IFS=$' \t\n'
echo "${#names[@]} names; the third is ${names[2]}"
```

In bash 4, `mapfile -t sales < file` does the same as the loop in a single line. In the 3.2 on macOS, `mapfile` does not exist, and the loop is the form that works in both.

## Files with spaces in their names

A list of files is where arrays make the biggest difference. Kept in a string, the list has no way of knowing where one name ends and the next begins; in an array, each name is an item:

```bash
mkdir photos && cd photos && touch beach.jpg "summer trip.jpg" hills.jpg
photos=(*.jpg)
echo "${#photos[@]} photos"
for photo in "${photos[@]}"; do
  echo "[$photo]"
done
```

The same goes for building a command's arguments bit by bit. Instead of gluing options and names into a string, collect them in an array and pass it with `"${a[@]}"`:

```bash,erro:No such file or directory
cp grades.txt "old grades.txt"
files="grades.txt old grades.txt"
grep -c ana $files
echo ---
options=(-c -i)
files=(grades.txt "old grades.txt")
grep "${options[@]}" ana "${files[@]}"
```

## No associative arrays

From bash 4 on there are **associative** arrays, where the index is a piece of text: `declare -A age` and then `age[ana]=31`. In the bash 3.2 on macOS, `declare -A` gives `invalid option`. There are two common ways around it.

For a few fixed pairs, two lists in the same order, walked through by index:

```bash
names=(ana bruno carla)
cities=(Boston Denver Austin)
for i in "${!names[@]}"; do
  echo "${names[$i]} lives in ${cities[$i]}"
done
```

For keys and values that come from a file, leave the data in the file and look it up when you need it. A function with a short `awk` stands in for `config[port]`:

```bash
value_of() {
  awk -v key="$1" '$1 == key { print $3 }' server.conf
}
echo "port: $(value_of port)"
echo "database: $(value_of database)"
```

One last bash 3.2 catch: with `set -u`, which the next chapter introduces, `"${a[@]}"` on an **empty** array gives `unbound variable` and ends the script. From bash 4.4 on, that no longer happens. The form `${a[@]+"${a[@]}"}` works in both: it only expands the array when it has at least one item.

```bash,falha,erro:unbound variable
set -u
extras=()
echo "how many: ${#extras[@]}"
echo "with the +: [${extras[@]+"${extras[@]}"}]"
echo "without it: [${extras[@]}]"
echo "this line never runs"
```
