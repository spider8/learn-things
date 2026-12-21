## Searching by name

`find` walks down a folder and every folder inside it, printing each path that passes the tests you gave it. The first argument is where to start; the tests come after it. With no tests at all, it lists everything.

The examples in this guide use a `photos` folder with a few subfolders, created before each one. The order in which `find` visits files is the file system's, not alphabetical; that's why nearly every example ends with `| sort`:

```bash
#| mkdir -p photos/2025 photos/2026/christmas photos/trash
#| touch photos/2025/beach.jpg photos/2025/IMG_0042.JPG 'photos/2026/new year party.jpg' photos/2026/christmas/tree.png photos/2026/christmas/dinner.jpeg photos/trash/a.tmp photos/trash/b.tmp photos/readme.txt
#| touch -t 202501150900 photos/2025/beach.jpg photos/2025/IMG_0042.JPG
#| head -c 30000 /dev/zero > photos/2026/video.mov
find photos | sort
```

`-name` matches the file name, without the folder, against a glob. The glob goes in quotes: `find` expands it, in each folder, not the shell, in the current one. `-iname` does the same ignoring case, and catches the camera photo:

```bash
#| mkdir -p photos/2025 photos/2026/christmas photos/trash
#| touch photos/2025/beach.jpg photos/2025/IMG_0042.JPG 'photos/2026/new year party.jpg' photos/2026/christmas/tree.png photos/2026/christmas/dinner.jpeg photos/trash/a.tmp photos/trash/b.tmp photos/readme.txt
#| touch -t 202501150900 photos/2025/beach.jpg photos/2025/IMG_0042.JPG
#| head -c 30000 /dev/zero > photos/2026/video.mov
find photos -name '*.jpg' | sort
echo "=========="
find photos -iname '*.jpg' | sort
```

Without the quotes, if the current folder has a `.jpg` in it, the shell swaps the glob for that file's name before `find` ever sees it, and the search is for that one name only.

## By type, size and date

`-type f` keeps only regular files, and `-type d`, only folders. `-size` compares the size, rounded up in the unit you wrote: `+10k` is more than 10 KiB. The rounding catches whoever writes `-1M` expecting "less than 1 MiB": a 2-byte file already counts as 1 MiB, and only empty ones pass. Use a smaller unit, like `-1024k`. With no unit, the number counts 512-byte blocks, which is almost never what you want:

```bash
#| mkdir -p photos/2025 photos/2026/christmas photos/trash
#| touch photos/2025/beach.jpg photos/2025/IMG_0042.JPG 'photos/2026/new year party.jpg' photos/2026/christmas/tree.png photos/2026/christmas/dinner.jpeg photos/trash/a.tmp photos/trash/b.tmp photos/readme.txt
#| touch -t 202501150900 photos/2025/beach.jpg photos/2025/IMG_0042.JPG
#| head -c 30000 /dev/zero > photos/2026/video.mov
find photos -type d | sort
echo "=========="
find photos -type f -size +10k
```

`-mtime` looks at the last modification date, in days: fractions of a day are dropped, so `+30` is 31 full days ago or more, and `-1`, within the last 24 hours. `-newer file` keeps what was modified after `file`. The two 2025 photos had their dates changed with `touch -t` when the folder was created:

```bash
#| mkdir -p photos/2025 photos/2026/christmas photos/trash
#| touch photos/2025/beach.jpg photos/2025/IMG_0042.JPG 'photos/2026/new year party.jpg' photos/2026/christmas/tree.png photos/2026/christmas/dinner.jpeg photos/trash/a.tmp photos/trash/b.tmp photos/readme.txt
#| touch -t 202501150900 photos/2025/beach.jpg photos/2025/IMG_0042.JPG
#| head -c 30000 /dev/zero > photos/2026/video.mov
find photos -type f -mtime +30 | sort
echo "=========="
find photos -type f -newer photos/2025/beach.jpg | sort
```

## Depth

`-maxdepth n` goes no more than `n` levels below the starting point, and `-mindepth n` skips whatever is above `n`. With `-maxdepth 1`, `find` becomes an `ls` that also shows hidden files; with `-mindepth 3`, all that's left is what's inside `photos/2026/christmas`:

```bash
#| mkdir -p photos/2025 photos/2026/christmas photos/trash
#| touch photos/2025/beach.jpg photos/2025/IMG_0042.JPG 'photos/2026/new year party.jpg' photos/2026/christmas/tree.png photos/2026/christmas/dinner.jpeg photos/trash/a.tmp photos/trash/b.tmp photos/readme.txt
#| touch -t 202501150900 photos/2025/beach.jpg photos/2025/IMG_0042.JPG
#| head -c 30000 /dev/zero > photos/2026/video.mov
find photos -maxdepth 1 | sort
echo "=========="
find photos -mindepth 3 -type f | sort
```

Both macOS and Linux `find` accept these. Put them right after the folder: GNU complains when they come after other tests.

## Combining tests: -o, ! and parentheses

Tests side by side all have to pass, like `&&`. `-o` is "or", and `!` negates the next test. To group, the parentheses are escaped, `\(` and `\)`, because the shell would give them another meaning:

```bash
#| mkdir -p photos/2025 photos/2026/christmas photos/trash
#| touch photos/2025/beach.jpg photos/2025/IMG_0042.JPG 'photos/2026/new year party.jpg' photos/2026/christmas/tree.png photos/2026/christmas/dinner.jpeg photos/trash/a.tmp photos/trash/b.tmp photos/readme.txt
#| touch -t 202501150900 photos/2025/beach.jpg photos/2025/IMG_0042.JPG
#| head -c 30000 /dev/zero > photos/2026/video.mov
find photos \( -name '*.jpg' -o -name '*.jpeg' \) | sort
echo "=========="
find photos -type f ! -iname '*.jp*g' | sort
```

Grouping matters when there's an action at the end. "And" binds tighter than "or", so `-name '*.jpg' -o -name '*.jpeg' -print` means "`*.jpg`, or else `*.jpeg` and print". Only the `.jpeg` comes out:

```bash
#| mkdir -p photos/2025 photos/2026/christmas photos/trash
#| touch photos/2025/beach.jpg photos/2025/IMG_0042.JPG 'photos/2026/new year party.jpg' photos/2026/christmas/tree.png photos/2026/christmas/dinner.jpeg photos/trash/a.tmp photos/trash/b.tmp photos/readme.txt
#| touch -t 202501150900 photos/2025/beach.jpg photos/2025/IMG_0042.JPG
#| head -c 30000 /dev/zero > photos/2026/video.mov
find photos -name '*.jpg' -o -name '*.jpeg' -print
```

## The whole path: -path and -prune

`-name` only sees the file name. `-path` matches the whole path, and in its glob `*` crosses slashes. To stay out of a folder, `-prune` stops the descent right there: "if the path is `photos/trash`, stop; otherwise, if it's a file, print it". With `-prune`, the `-print` at the end is required, or the pruned folder gets printed too:

```bash
#| mkdir -p photos/2025 photos/2026/christmas photos/trash
#| touch photos/2025/beach.jpg photos/2025/IMG_0042.JPG 'photos/2026/new year party.jpg' photos/2026/christmas/tree.png photos/2026/christmas/dinner.jpeg photos/trash/a.tmp photos/trash/b.tmp photos/readme.txt
#| touch -t 202501150900 photos/2025/beach.jpg photos/2025/IMG_0042.JPG
#| head -c 30000 /dev/zero > photos/2026/video.mov
find photos -type f -path '*/christmas/*' | sort
echo "=========="
find photos -path photos/trash -prune -o -type f -print | sort
```

That's what you use to skip `node_modules` or `.git` when searching a project.

## Acting on what it found: -exec and -delete

`-exec command {} \;` runs the command once for each file, with `{}` replaced by the path; the `\;` marks the end of the command. With `{} +` at the end, `find` gathers several paths and runs the command just once for all of them, like `xargs` below. It's much faster with lots of files. On the second line, a single `ls` gets all four photos at once and prints them in order:

```bash
#| mkdir -p photos/2025 photos/2026/christmas photos/trash
#| touch photos/2025/beach.jpg photos/2025/IMG_0042.JPG 'photos/2026/new year party.jpg' photos/2026/christmas/tree.png photos/2026/christmas/dinner.jpeg photos/trash/a.tmp photos/trash/b.tmp photos/readme.txt
#| touch -t 202501150900 photos/2025/beach.jpg photos/2025/IMG_0042.JPG
#| head -c 30000 /dev/zero > photos/2026/video.mov
find photos -name '*.tmp' -exec echo about to delete {} \; | sort
find photos -iname '*.jp*g' -exec ls {} +
```

`-delete` deletes what it found. Run it without first, look at the list, and only then add `-delete` at the end, after all the tests. At the start of the line, it would delete everything before testing anything:

```bash
#| mkdir -p photos/2025 photos/2026/christmas photos/trash
#| touch photos/2025/beach.jpg photos/2025/IMG_0042.JPG 'photos/2026/new year party.jpg' photos/2026/christmas/tree.png photos/2026/christmas/dinner.jpeg photos/trash/a.tmp photos/trash/b.tmp photos/readme.txt
#| touch -t 202501150900 photos/2025/beach.jpg photos/2025/IMG_0042.JPG
#| head -c 30000 /dev/zero > photos/2026/video.mov
find photos -name '*.tmp' -delete
find photos/trash | sort
```

## xargs: from a list to arguments

Many commands don't read file names from their input; they want the names as arguments. `xargs` reads its input and calls the command with what it read at the end of the command line:

```bash
#| mkdir -p photos/2025 photos/2026/christmas photos/trash
#| touch photos/2025/beach.jpg photos/2025/IMG_0042.JPG 'photos/2026/new year party.jpg' photos/2026/christmas/tree.png photos/2026/christmas/dinner.jpeg photos/trash/a.tmp photos/trash/b.tmp photos/readme.txt
#| touch -t 202501150900 photos/2025/beach.jpg photos/2025/IMG_0042.JPG
#| head -c 30000 /dev/zero > photos/2026/video.mov
find photos -type f -size +10k | xargs wc -c
```

The problem is how it splits the input: on any space or line break, and it also gives special meaning to quotes, apostrophes and backslashes. A name like `mom's cake.jpg` stops everything with `unterminated quote`. A name with a space turns into several arguments, and the command looks for files that don't exist:

```bash,falha,erro:No such file or directory
#| mkdir -p photos/2025 photos/2026/christmas photos/trash
#| touch photos/2025/beach.jpg photos/2025/IMG_0042.JPG 'photos/2026/new year party.jpg' photos/2026/christmas/tree.png photos/2026/christmas/dinner.jpeg photos/trash/a.tmp photos/trash/b.tmp photos/readme.txt
#| touch -t 202501150900 photos/2025/beach.jpg photos/2025/IMG_0042.JPG
#| head -c 30000 /dev/zero > photos/2026/video.mov
find photos -name '*.jpg' | xargs ls
```

The way out is to separate the names with a character no file name can contain, the null byte. `-print0` makes `find` end each path with it, and `-0` makes `xargs` split on it alone. The two go together:

```bash
#| mkdir -p photos/2025 photos/2026/christmas photos/trash
#| touch photos/2025/beach.jpg photos/2025/IMG_0042.JPG 'photos/2026/new year party.jpg' photos/2026/christmas/tree.png photos/2026/christmas/dinner.jpeg photos/trash/a.tmp photos/trash/b.tmp photos/readme.txt
#| touch -t 202501150900 photos/2025/beach.jpg photos/2025/IMG_0042.JPG
#| head -c 30000 /dev/zero > photos/2026/video.mov
find photos -name '*.jpg' -print0 | xargs -0 ls
```

When the list comes in empty, macOS `xargs` doesn't call the command, and the Linux (GNU) one calls it once, with no arguments at all. In a script that runs on both, `xargs -r` asks for the macOS behavior.

`-n 2` passes at most two arguments per call. `-I {}` calls the command once per line, with `{}` replaced by the whole line, anywhere in the command. `-J %`, which only exists on BSD, puts all the arguments at once where the `%` is, handy when they don't go at the end, as with `mv`. `-P 4` runs up to four calls at the same time:

```bash
#| mkdir -p photos/2025 photos/2026/christmas photos/trash
#| touch photos/2025/beach.jpg photos/2025/IMG_0042.JPG 'photos/2026/new year party.jpg' photos/2026/christmas/tree.png photos/2026/christmas/dinner.jpeg photos/trash/a.tmp photos/trash/b.tmp photos/readme.txt
#| touch -t 202501150900 photos/2025/beach.jpg photos/2025/IMG_0042.JPG
#| head -c 30000 /dev/zero > photos/2026/video.mov
echo a b c d e | xargs -n 2 echo
find photos -name '*.tmp' | sort | xargs -I {} echo cp {} {}.bak
find photos -name '*.tmp' | sort | xargs -J % echo mv % photos/2026
```

## A loop over each file

When each file needs more than one command, or a shell expansion, the answer is a loop. To read `-print0` output, `read` needs `-d ''`, which makes it stop at the null byte instead of the line break, on top of the `IFS=` and `-r` from the loops chapter. Here, every `.jpeg` becomes `.jpg`, with `${f%.jpeg}` from the expansions chapter stripping the old extension:

```bash
#| mkdir -p photos/2025 photos/2026/christmas photos/trash
#| touch photos/2025/beach.jpg photos/2025/IMG_0042.JPG 'photos/2026/new year party.jpg' photos/2026/christmas/tree.png photos/2026/christmas/dinner.jpeg photos/trash/a.tmp photos/trash/b.tmp photos/readme.txt
#| touch -t 202501150900 photos/2025/beach.jpg photos/2025/IMG_0042.JPG
#| head -c 30000 /dev/zero > photos/2026/video.mov
find photos -name '*.jpeg' -print0 | while IFS= read -r -d '' f; do
  mv "$f" "${f%.jpeg}.jpg"
done
find photos -name '*.jp*g' | sort
```

A `while` after a `|` runs in a subshell, and any variables it changes are gone when the loop ends. To count or accumulate, feed the `find` output to the loop with `< <(...)`, process substitution, and the loop runs in the current shell:

```bash
#| mkdir -p photos/2025 photos/2026/christmas photos/trash
#| touch photos/2025/beach.jpg photos/2025/IMG_0042.JPG 'photos/2026/new year party.jpg' photos/2026/christmas/tree.png photos/2026/christmas/dinner.jpeg photos/trash/a.tmp photos/trash/b.tmp photos/readme.txt
#| touch -t 202501150900 photos/2025/beach.jpg photos/2025/IMG_0042.JPG
#| head -c 30000 /dev/zero > photos/2026/video.mov
n=0
while IFS= read -r -d '' f; do
  n=$((n + 1))
done < <(find photos -type f -print0)
echo "$n files"
```

Never write `for f in $(find ...)`: the result of `$( )` gets split on spaces, and `new year party.jpg` turns into three names.

## Cheat sheet

```text
find folder                         everything, recursively
-name '*.jpg'  -iname '*.jpg'       by name (glob in quotes)
-type f  -type d                    files, folders
-size +10k  -size -1024k            over 10 KiB, under 1 MiB
-mtime +30  -mtime -1               31 days ago or more, last 24 hours
-newer file                         modified after file
-maxdepth n  -mindepth n            depth (right after the folder)
a b                                 both (and)
a -o b                              one or the other (or)
! a                                 negation
\( a -o b \)                        grouping
-path '*/x/*'                       by the whole path
-path p -prune -o ... -print        skip folder p
-exec cmd {} \;                     one call per file
-exec cmd {} +                      one call for many
-delete                             delete (always at the end)
-print0 | xargs -0 cmd              names with spaces, no surprises
xargs -n 2  -I {}  -J %  -P 4       per call, per line, in the middle, parallel
while IFS= read -r -d '' f          safe loop over find -print0
done < <(find ... -print0)          the loop in the current shell
```
