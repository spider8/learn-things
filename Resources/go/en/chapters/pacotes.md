## A package is a folder

Every Go file starts by saying which package it belongs to, and all the files in the same folder belong to the same package. A package is the unit that organizes code: inside it, everything sees everything; from outside, only what it **exports**.

```text
shop/
├── go.mod
├── main.go            package main
├── stock/
│   ├── stock.go       package stock
│   └── reserve.go     package stock
└── price/
    └── price.go       package price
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

To use a package from another module, `go get` downloads it and records the version in `go.mod`, and `go.sum` keeps the hash of every downloaded module, so nobody can swap the code underneath you:

```text
$ go get github.com/google/uuid@v1.6.0
go: added github.com/google/uuid v1.6.0

$ go mod tidy        # removes what is no longer used and adds what is missing
```

Versions follow semantic versioning (`v1.6.0`: major, minor, patch), and a new major version (`v2`) changes the import path (`.../uuid/v2`), so both can live side by side. In this app, programs run without internet access and only with the standard library, which is already big enough for almost everything a course needs.

## internal

A package inside a folder called `internal` can only be imported by code in the parent folder of `internal` or below it. It is the way to split a module into several packages without the inner ones becoming part of its public interface:

```text
shop/
├── internal/
│   └── database/      only shop/... can import it
└── price/             anyone can import it
```

## Initialization order

Before `main`, each package initializes its package-level variables and then runs its `init` functions, in the order they appear. The exception is a variable that uses another one declared further down: it waits for that one. Imported packages initialize before the packages that import them:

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

`t.Errorf` marks the test as failed and keeps going; `t.Fatalf` marks it and stops right there. For several cases of the same function, the Go pattern is the **table**: a slice of structs with the input and the expected result, walked in a loop:

```go,ignore
func TestWithDiscount(t *testing.T) {
	cases := []struct {
		amount, percent, want int
	}{
		{200, 10, 180},
		{99, 50, 49},
		{0, 30, 0},
	}
	for _, c := range cases {
		if got := WithDiscount(c.amount, c.percent); got != c.want {
			t.Errorf("WithDiscount(%d, %d) = %d, want %d",
				c.amount, c.percent, got, c.want)
		}
	}
}
```

Adding a case means adding a line. The tests for this app's exercises use the `check` function in place of the `if` with `t.Errorf` and, in general, one function per situation instead of a table, so that each one shows up in the list with its own title.

```text
$ go test ./...              # every package in the module
$ go test -run Discount -v   # only the tests with Discount in the name, showing each one
```

## Documentation

The comment right above an exported name, starting with the name itself, is its documentation. `go doc` shows it in the terminal, and the pkg.go.dev site shows it for every public module:

```text
$ go doc strings.Fields
func Fields(s string) []string
    Fields splits the string s around each instance of one or more consecutive
    white space characters...
```

Reading the standard library documentation is a habit that pays off quickly: the `strings`, `strconv`, `slices`, `maps`, `time` and `errors` packages already solve a good part of what you would otherwise write by hand.
