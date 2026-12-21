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

`%!d(string=Rita)` means: the `%d` verb got a value of type `string`. This is where `go vet` comes in. It knows the `fmt` verbs and points out the problem before the program runs. In this app, the warning shows up in the editor. In the exercises, `go test` runs that part of `go vet` before the tests, and a wrong verb stops the tests from running.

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

## Runes

To talk about letters, Go has the **rune**: the `rune` type, which is an `int32` holding the Unicode number of a character. A rune literal uses single quotes:

```go
letter := 'é'
fmt.Println(letter)
fmt.Printf("%c %T %U\n", letter, letter, letter)
```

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

That is three people and two invisible characters that join them: five runes, in 18 bytes. For ordinary English text, counting runes is usually enough.

The chapter on loops shows `for range` over a string, which goes rune by rune and is the usual way to walk through letters.

## Joining and transforming

`+` joins strings. Since a `string` is immutable, each `+` creates a new string, which is perfectly fine for a few pieces. To build a big string bit by bit, inside a loop, there is `strings.Builder`, which gathers the pieces without creating a new string at every step. The `strings` package has the everyday operations:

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
