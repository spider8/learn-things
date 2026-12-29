## Three ways to print

The `fmt` package has three printing functions you will use all the time:

- `fmt.Println` prints the values separated by spaces and ends with a newline.
- `fmt.Print` prints the values with no newline at the end, and only puts a space between two values when neither of them is a string.
- `fmt.Printf` takes a **template** and fills in the blanks with the values, in order.

```go
name := "Rita"
age := 32
fmt.Println("name:", name, "age:", age)
fmt.Print("no ", "line ", "break")
fmt.Print("\n")
fmt.Printf("%s is %d years old\n", name, age)
```

Each `%` in the `Printf` template is a **verb**: it says how the matching value turns into text. `Printf` doesn't add a newline: you write the `\n` at the end of the template yourself.

## The verbs

The most common ones:

| Verb | Shows | Example |
|---|---|---|
| `%v` | any value, in the default format | `42`, `true`, `[1 2 3]` |
| `%d` | an integer in decimal | `42` |
| `%f` | a number with decimal places | `3.141593` |
| `%.2f` | with two decimal places | `3.14` |
| `%s` | a string | `Rita` |
| `%q` | a quoted string, with escapes | `"Rita"` |
| `%x` | an integer or a string in hexadecimal | `2a` |
| `%#v` | the value as you write it in Go | `[]int{1, 2, 3}` |
| `%t` | a `bool` | `true` |
| `%T` | the **type** of the value | `float64` |
| `%%` | a percent sign | `%` |

`%v` works with anything, and it is what `Println` uses under the hood. `%T` is great for checking what the compiler inferred:

```go
price := 9.9
quantity := 3
fmt.Printf("%v is %T and %v is %T\n", price, price, quantity, quantity)
fmt.Printf("total: %.2f\n", price*float64(quantity))
fmt.Printf("%q\n", "with \"quotes\" and\ttab")
fmt.Printf("10%% off\n")
```

A number between the `%` and the letter sets the minimum **width**. The value is aligned to the right, and with a `-` in front, to the left. With that you can build simple tables:

```go
fmt.Printf("%-8s|%6s\n", "item", "price")
fmt.Printf("%-8s|%6.2f\n", "coffee", 4.5)
fmt.Printf("%-8s|%6.2f\n", "bread", 0.75)
fmt.Printf("%03d\n", 7) // leading zeros
```

The width counts runes, and it is a minimum: a value bigger than it comes out whole. The number after the point changes meaning with the verb. In `%f`, it says how many decimal places; in `%s`, how many runes come out at most, and there it cuts. In `%d`, it is the minimum number of digits: `%.3d` writes 7 as `007`, and then the `0` of the width stops counting. That is why the figure turns it off for the integer.

```figure verb-anatomy
Change each part of the verb and watch the text it produces.
```

## Sprintf builds the text without printing it

Every printing function has a sibling with an `S` in front (for *string*), which returns the text instead of writing it to the screen. `fmt.Sprintf` is how you build formatted text in Go:

```go
item := "coffee"
price := 4.5
line := fmt.Sprintf("%s: $%.2f", item, price)
fmt.Println(len(line), line)
```

There is also `fmt.Errorf`, which builds an error message the same way. It comes back in the chapter on errors.

## go vet checks the verbs

The compiler doesn't look inside the template string: to it, `"%d"` is a string like any other. A wrong verb compiles and, when it runs, prints an error marker in the middle of the output:

```go,aviso
name := "Rita"
fmt.Printf("hello, %d\n", name)
```

`%!d(string=Rita)` means: the `%d` verb got a value of type `string`. A verb with no value prints `%!s(MISSING)`, and a value with no verb, `%!(EXTRA string=x)`. This is where `go vet` comes in. It knows the `fmt` verbs and points out the problem before the program runs. In this app, the warning shows up in the editor. In the exercises, `go test` runs that part of `go vet` before the tests, and a wrong verb stops the tests from running.

## Strings are bytes

A `string` in Go is an immutable sequence of **bytes**, usually holding UTF-8 text. In UTF-8, plain unaccented letters take one byte each, and accented letters, emoji and other symbols take two to four. `len` counts bytes, not letters:

```go
fmt.Println(len("Go"))
fmt.Println(len("née"))
fmt.Println(len("🐹"))
```

Indexing a `string` with `[i]` also returns a byte, of type `byte` (which is `uint8`). For text with only plain letters, that matches the letter; for anything else, you get a piece of a letter:

```go
s := "née"
fmt.Println(s[0], s[1], s[2])
fmt.Printf("%c %x\n", s[0], s[1])
```

The `n` is byte 110. The `é` takes two bytes, `c3` and `a9` in hexadecimal, and neither of them, on its own, is a letter.

Inside, a `string` is two words of memory, 16 bytes: the address of the bytes and how many there are. That explains what is cheap. `len(s)` only reads the second number, without walking through anything. Passing a one-megabyte text to a function copies 16 bytes, not the megabyte. And a piece, like `s[1:]`, is another pair that points into the same bytes. Sharing the bytes is only safe because nobody can change them, and the compiler makes sure of it:

```go,compile_fail,erro:cannot assign to s[0]
s := "née"
s[0] = 'f'
fmt.Println(s)
```

## Runes

To talk about letters, Go has the **rune**: the `rune` type, which is an `int32` holding the Unicode number of a character. A rune literal uses single quotes:

```go
letter := 'é'
fmt.Println(letter)
fmt.Printf("%c %T %U\n", letter, letter, letter)
```

What is missing is how whoever reads the bytes finds out where a letter starts. The start of each byte tells. A byte that starts with `0` is a whole rune. The first byte of a two-byte rune starts with `110`, of a three-byte one with `1110` and of a four-byte one with `11110`, and every continuation byte starts with `10`. What is left after those marks are the bits of the number. The `é` is `c3 a9`, which in binary is `11000011 10101001`: take away the `110` and the `10`, and `00011` and `101001` are left, which together make 233, the `U+00E9` of the example.

```figure utf8-bytes
Type some text: the same word counted in letters, runes and bytes.
```

Two things follow. A text with nothing but ASCII, the old set of unaccented letters, is already UTF-8, byte for byte. And from any point of a text you can find the start of the letter: just go back while the byte starts with `10`.

There are two ways to count letters instead of bytes: convert the text to a list of runes, `[]rune(s)`, or use the `unicode/utf8` package, which counts without creating the list:

```go
s := "résumé"
fmt.Println(len(s), len([]rune(s)), utf8.RuneCountInString(s))
```

A rune isn't always what the reader sees as one character. Some emoji are a single drawing on the screen, made of several runes:

```go
family := "👨‍👩‍👧"
fmt.Println(len(family), utf8.RuneCountInString(family))
```

That is three people and two invisible characters that join them: five runes, in 18 bytes. For ordinary English text, counting runes is usually enough, with one exception that shows up on the Mac. The `é` has two forms in Unicode: a single rune, `U+00E9`, or an `e` followed by a loose accent, `U+0301`. On the screen they look the same, and for `==` they are different texts:

```go
joined, split := "\u00e9", "e\u0301"
fmt.Println(joined, split, joined == split)
fmt.Println(len(joined), len(split))
```

File names can come in the second form. Before you compare texts from different places, you have to **normalize** both, that is, bring them to the same form, the job of the package `golang.org/x/text/unicode/norm`.

The chapter on loops shows `for range` over a string, which goes rune by rune and is the usual way to walk through letters.

## Joining and transforming

`+` joins strings. Since a `string` is immutable, each `+` creates a new string and copies into it everything that was already there. For a word or a line, that costs nothing you would notice, and `+` is the clearest option. In a loop, it does cost. Joining a thousand letters with `s += "a"` copies 1 byte, then 2, then 3, up to 999: almost half a million bytes to build a text of a thousand.

`strings.Builder` keeps the pieces in a block with room to spare, and only copies when the block fills up and is swapped for a bigger one:

```go
var b strings.Builder
b.WriteString("bread")
b.WriteString(", ")
b.WriteString("coffee")
fmt.Println(b.String(), b.Len())
```

```figure concat-cost
Bytes copied to build a string piece by piece, with `+` and with `strings.Builder`.
```

On a Mac with an Apple chip, the thousand rounds took 96 microseconds with `+=` and 3 with the Builder.

The `strings` package has the other everyday operations:

```go
name := "  Rita Lee  "
clean := strings.TrimSpace(name)
fmt.Println(strings.ToUpper(clean))
fmt.Println(strings.Contains(clean, "Lee"), strings.HasPrefix(clean, "Ri"))
fmt.Println(strings.Repeat("=", 10))
fmt.Println(strings.ReplaceAll("a-b-c", "-", "/"))
```

To convert between text and numbers, use the `strconv` package. `strconv.Itoa` writes a number as text; the way back, `strconv.Atoi`, can fail, so it waits for the chapter on errors. A conversion like `string(65)` doesn't do what it looks like: it creates the string with the rune numbered 65, `"A"`, and `go vet` warns about it.

```go
n := 42
text := strconv.Itoa(n)
fmt.Println(text + "!")
fmt.Println(fmt.Sprint(n) + "?")
```
