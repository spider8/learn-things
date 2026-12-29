## A package is a folder

Every Go file starts by saying which package it belongs to, and all the files in the same folder belong to the same package. A package is the unit that organizes code: inside it, everything sees everything; from outside, only what it **exports**.

```pastas
shop/
  go.mod
  main.go        package main
  stock/
    stock.go     package stock
    reserve.go   package stock
  price/
    price.go     package price
```

The `main` package is special: it is the only one that becomes an executable, and it needs a `func main`. The others are libraries, imported by whoever needs them. The two files in `stock/` are a single package: a function declared in `reserve.go` can be called from `stock.go` without any import.

## A capital letter exports

There are no `public` or `private` keywords. A name that starts with a capital letter is exported, visible from outside the package; with a lowercase letter, it only exists inside it. The rule applies to functions, types, variables, constants, struct fields and methods:

```go,ignore
package price

// Exported: other packages call price.WithDiscount.
func WithDiscount(amount, percent int) int {
	return amount - round(amount*percent, 100)
}

// Only the price package uses it.
func round(a, b int) int {
	return (a + b/2) / b
}
```

The standard library works the same way. Using a name the package doesn't export is a compile error, and sometimes the compiler even suggests the right one:

```go,compile_fail,erro:undefined: strings.toUpper
fmt.Println(strings.toUpper("go"))
```

A lowercase field in an exported struct is hidden too, and that is how Go protects data: the package offers methods that keep the rules, and nobody outside touches the field directly.

```go,compile_fail,erro:cannot refer to unexported field
var b strings.Builder
b.WriteString("hello")
fmt.Println(b.buf)
```

## Modules and go.mod

A **module** is a set of packages that are versioned and distributed together. It is defined by a `go.mod` file at its root, created with `go mod init`:

```text
$ go mod init github.com/ana/shop
go: creating new go.mod: module github.com/ana/shop

$ cat go.mod
module github.com/ana/shop

go 1.25
```

The module name is the start of the import path of all its packages. The shop's `main.go` imports the package in the `stock/` folder as `github.com/ana/shop/stock`, and uses the name declared in `package`, which by convention is the last piece of the path:

```go,ignore
package main

import (
	"fmt"

	"github.com/ana/shop/stock"
)

func main() {
	fmt.Println(stock.Available("coffee"))
}
```

The `go 1.25` line states the minimum language version the module uses. `go mod init` picks the number based on the Go you have installed, so on your machine it may be different. The exercises in this app are a module called `exercicio`, with `go 1.25`.

## Dependencies

To use a package from another module, `go get` downloads it and records the version in `go.mod`. The `go.sum` file keeps the hash of every downloaded module, so nobody can swap the code underneath you:

```text
$ go get rsc.io/quote@v1.5.2
go: added golang.org/x/text v0.0.0-20170915032832-14c0d48ead0c
go: added rsc.io/quote v1.5.2
go: added rsc.io/sampler v1.3.0

$ go mod tidy        # removes what is no longer used and adds what is missing
```

You asked for one module and got three, because `quote` uses `sampler`, which uses `text`. Look at the version of `sampler`: there are newer ones than v1.3.0, and none of them came in. The `go.mod` of `quote` asks for v1.3.0, and in Go that request means "**at least** this one".

When two modules ask for different versions of a third, the **highest one requested** goes in. It satisfies both, because each only set a minimum. A version nobody asked for never goes in, no matter how new it is:

```figure version-selection
Each module asks for a minimum, and Go uses the highest of the minimums.
```

The result is a build that repeats itself. Other package managers pick the newest version that fits, and the outcome changes the day someone publishes one. Here, the same `go.mod` gives the same versions today and next year, and only changes when you say so, with `go get`.

The rule leans on semantic versioning (`v1.5.2`: major, minor, patch), where a new minor or patch version doesn't break those who used the previous one. A change that does break needs a new major number, and from 2 on it becomes part of the import path: `rsc.io/quote/v3` is a different module to Go, and can live alongside `rsc.io/quote` in the same program.

In this app, programs run without internet access and only with the standard library, which is already big enough for almost everything a course needs.

## internal

A package inside a folder called `internal` can only be imported by code in the parent folder of `internal` or below it. It is the way to split a module into several packages without the inner ones becoming part of its public interface:

```pastas
shop/
  internal/
    database/   only shop/... can import it
  price/        anyone can import it
```

## Initialization order

A lot happens before the first line of `main`. Each package computes its package-level variables and then runs its `init` functions, in the order they appear:

```go
var version = load()

func load() string {
	fmt.Println("1. package variables")
	return "1.0"
}

func init() {
	fmt.Println("2. init")
}

func main() {
	fmt.Println("3. main, version", version)
}
```

With several packages, a single rule applies: a package only starts once all the ones it imports have finished, `init` included. That way, code that uses `price.Rate` never finds it half done. Inside a package, the order is that of the file, with one exception: a variable that uses another one declared further down waits for it.

```figure init-order
From the imported packages up to `main`: variables first, then each package's `init`.
```

The same rule explains why two packages **can't import each other**. If `shop` imports `price` and `price` imports `shop`, each would have to be ready before the other, and the compiler refuses with `import cycle not allowed`. The same goes for a longer loop that passes through five packages.

The cycle usually shows up when both need the same type. The most common cure is to move that type to a third package, which both import and which imports neither of them. The other is for one of the sides to declare an interface with the methods it needs, instead of importing the concrete type.

Nobody can call `init`, and it takes and returns nothing. It is useful for preparing a table or registering something, but it hides work that happens just by importing a package. Use it sparingly.

## Tests

A package's tests live in files ending in `_test.go`, in the same folder, and only `go test` compiles them. Each `TestXxx(t *testing.T)` function is a test:

```go,ignore
package price

import "testing"

func TestWithDiscount(t *testing.T) {
	got := WithDiscount(200, 10)
	if got != 180 {
		t.Errorf("WithDiscount(200, 10) = %d, want 180", got)
	}
}
```

`t.Errorf` marks the test as failed and keeps going; `t.Fatalf` marks it and stops right there. For several cases of the same function, the Go pattern is the **table**: a slice of structs with the input and the expected result, walked in a loop. `t.Run` turns each line into a test with a name of its own:

```go,ignore
func TestWithDiscount(t *testing.T) {
	cases := []struct {
		name                  string
		amount, percent, want int
	}{
		{"exact", 200, 10, 180},
		{"half a cent", 99, 50, 49},
		{"zero amount", 0, 30, 0},
	}
	for _, c := range cases {
		t.Run(c.name, func(t *testing.T) {
			if got := WithDiscount(c.amount, c.percent); got != c.want {
				t.Errorf("WithDiscount(%d, %d) = %d, want %d",
					c.amount, c.percent, got, c.want)
			}
		})
	}
}
```

Adding a case means adding a line. Suppose someone replaces the rounding in `WithDiscount` with a plain division. `go test` tells you which line of the table noticed, and the others run anyway:

```text
$ go test ./...
--- FAIL: TestWithDiscount (0.00s)
    --- FAIL: TestWithDiscount/half_a_cent (0.00s)
        price_test.go:17: WithDiscount(99, 50) = 50, want 49
FAIL

$ go test -run Discount -v          # only the tests with Discount in the name, one by one
$ go test -run 'Discount/half' ./...  # a single line of the table
```

When you fix a bug, start with the test: write the case that shows it, **watch it fail**, and only then touch the code. A test that has never failed may be checking the wrong thing.

`go test -cover` tells you how much of the code the tests made run. It is good for finding what nobody tests, not for proving that the code is right. With the `200, 10` case alone, the coverage of `WithDiscount` is already 100%, with the right rounding or the wrong one: both give 180. What catches bugs are the **boundary** cases, such as zero, empty, the last one that fits and the first one that doesn't.

The same command measures speed. A **benchmark** is a `BenchmarkXxx` function, and `b.Loop()`, available since Go 1.24, repeats the body until the measured time is stable:

```go,ignore
func BenchmarkWithPlus(b *testing.B) {
	for b.Loop() {
		WithPlus(parts) // joins 100 pieces with s += p
	}
}
```

```text
$ go test -bench=. -benchmem
BenchmarkWithPlus-12      186232    9662 ns/op    42216 B/op    99 allocs/op
BenchmarkWithJoin-12     1855626     662.7 ns/op    896 B/op     1 allocs/op
```

After the name come how many times the body ran and, per run, the nanoseconds, the bytes requested from the heap and the number of allocations. `strings.Join` works out the size first and allocates only once. `+=` creates a new string for each piece, and so it loses by about fourteen to one. The time changes from one machine to another; the number of allocations almost never does, and it is the best place to start looking.

The tests for this app's exercises use the `check` function in place of the `if` with `t.Errorf` and, in general, one function per situation instead of a table, so that each one shows up in the list with its own title.

## Documentation

The comment right above an exported name, starting with the name itself, is its documentation. `go doc` shows it in the terminal, and the pkg.go.dev site shows it for every public module:

```text
$ go doc strings.Fields
package strings // import "strings"

func Fields(s string) []string
    Fields splits the string s around each instance of one or more consecutive
    white space characters...
```

Reading the standard library documentation is a habit that pays off quickly: the `strings`, `strconv`, `slices`, `maps`, `time` and `errors` packages already solve a good part of what you would otherwise write by hand.
