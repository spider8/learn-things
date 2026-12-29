## A language that is small on purpose

Go was born at Google, between 2007 and 2009, in the hands of Robert Griesemer, Rob Pike and Ken Thompson. What bothered them was practical: large C++ programs took many minutes to compile, and code written by large teams was hard to read because each person used a different piece of a huge language.

Their answer was a language with few pieces. You can read the whole specification in an afternoon, there is a single keyword for loops (`for`) and a single accepted formatting for code. In return for that restraint, Go gives you:

- **Fast compilation.** Whole projects compile in seconds, and the compiler is fast enough for you to run it after every small change.
- **A single executable.** The result of a build is one file that runs on its own, with no virtual machine and no libraries to install alongside it.
- **Managed memory.** A garbage collector frees what nobody uses anymore, with no `free` and no ownership rules to learn before you write your first line.
- **Concurrency in the language itself.** Goroutines and channels, which you will see in the last chapters, are part of the syntax, not of a library.

Go is used mostly for servers, command-line tools and infrastructure: Docker, Kubernetes and the Go compiler itself are written in Go.

## A whole program

This is a complete program, the way it looks in a `main.go` file:

```go
package main

import "fmt"

func main() {
	fmt.Println("Hello, Gopher!")
}
```

Each line has a job:

- `package main` says the file belongs to the `main` package. Every Go file starts by declaring its package, and `main` is the special name of the package that becomes an executable.
- `import "fmt"` brings in the `fmt` package (short for *format*), from the standard library, which knows how to write to the screen.
- `func main()` is the function where the program starts. When it returns, the program ends.
- `fmt.Println` calls the `Println` function from the `fmt` package. The name starts with a capital letter because in Go only names that start with a capital letter can be used from outside their package.

In the chapters, most examples show only the core of the program, so the same three lines don't repeat all the time. The run button fills in the rest: it adds `package main`, the `import` lines for the packages the code uses and, when it is missing, the `func main` around it. This example runs just like the one above:

```go
fmt.Println("Hello again")
fmt.Println(40 + 2)
```

## From text to executable

Go is a **compiled** language: before it runs, the whole code is read, checked and translated into machine instructions. In an interpreted language, like Python, your code is executed by another program, the interpreter, which does that work while everything is already running.

```text
$ go build -o hello .    # compiles the current folder into an executable called hello
$ ./hello
Hello, Gopher!

$ go run .               # compiles into a temporary place and runs it right away
Hello, Gopher!
```

`go build` works in four stages. First it reads the text and checks the **syntax**: the braces, the parentheses, the form of each statement. Then it checks the **names and types**: whether each name exists and is used, and whether the values fit together. Only then does it generate the **machine code**, one package at a time. Finally, **linking** joins your code, the code of the packages it uses and Go's own code into a single file.

```figure build-pipeline
Pick a program and see at which stage it stops, or what goes into the executable.
```

Compiling first has two consequences you will feel all the time. The first is speed: the compiled program runs with nothing in between, and is usually much faster than the same program in an interpreted language. The second is that many errors show up **before** the program runs. A function called with the wrong type of argument never gets to execute: the compiler rejects the program and tells you where the problem is.

And the build is fast because the language helps. An unused `import` is an error, and two packages can't import each other. So each package is compiled only once, after the ones it imports, and the result goes into a cache, so that what hasn't changed isn't done again. On a Mac with an Apple chip, compiling the "Hello" from scratch, with the 57 packages of the standard library it ends up using, took 2.4 seconds. With the cache, 0.07.

The executable carries a small *runtime* with it, the Go code that takes care of the garbage collector and the goroutines. That is why a "hello world" in Go takes about 2 MB, but it is also why it runs on any Mac with the same architecture without installing anything.

## A demanding compiler

In Go, some things that other languages only warn about are **errors**. A variable that is declared inside a function and never used stops the build:

```go,compile_fail,erro:declared and not used
total := 10
```

So does an `import` the file doesn't use:

```go,compile_fail,erro:imported and not used
package main

import (
	"fmt"
	"os"
)

func main() {
	fmt.Println("I only use fmt")
}
```

It feels too strict when you are experimenting, and at first it gets in the way. The reason is that a forgotten variable is almost always a real bug (a calculation made and never used, or a name mistyped somewhere else), and an extra `import` makes the build slower for nothing. When you really want to throw a value away, assign it to the blank identifier, `_`, which exists for that:

```go
total := 10
_ = total
```

Compiler messages always follow the same format: file, line, column and the problem.

```text
./main.go:4:2: declared and not used: total
```

Read the whole message, slowly. In this app, the most common errors come with a plain-language explanation right below them, but the original message is still there, because that is the one you will run into outside of here.

## Comments

A one-line comment starts with `//`. A block comment goes between `/*` and `*/`, but in practice almost all Go code uses only `//`:

```go
// This line does nothing in the program.
fmt.Println("but this one does") // and a comment can go at the end of a line
/* a block
   of several lines */
```

The comment right above a function, starting with its name, is its **doc comment**. Tools like `go doc` and the pkg.go.dev site show that text as the function's documentation:

```go,ignore
// Double returns twice n.
func Double(n int) int {
	return n * 2
}
```

## One formatting only

All Go code in the world looks the same, because there is a tool, `gofmt`, that decides the formatting: tabs for indentation, the opening brace on the same line, spaces around operators according to precedence. There is no arguing about style, and you read the code of any project as if it were your own.

The brace on the same line is not just style. In Go, as in C, statements end with a semicolon, but the compiler is the one that writes them. At the end of a line, it puts a `;` if the last symbol there is a name, a number, a text, one of the words `break`, `continue`, `fallthrough` and `return`, or one of these signs: `++`, `--`, `)`, `]` and `}`. The line `func main()` ends in `)`. With the brace below it, the function ends before it starts:

```go,compile_fail,erro:syntax error
package main

import "fmt"

func main()
{
	fmt.Println("brace on the wrong line")
}
```

The same rule explains two other stumbles that come back in the next chapters: the `else` has to stay on the line of the closing brace, and a list written over several lines needs a comma after the last item too.

```figure semicolon-insertion
Where Go puts the semicolons you don't write.
```

Next to `gofmt` there is `go vet`, which looks for mistakes that compile but are almost certainly wrong, like a `Printf` with the wrong number of arguments. In this app, `go vet` runs with every program, and what it finds shows up as a warning.

## How the exercises work

Each exercise is a Go file with a task: make it compile, implement a function, refactor without using a certain word, or predict what a program does before running it. When you click Run Tests, the course runs `go test` with tests written for that exercise. A test is a function whose name starts with `Test`:

```go,ignore
// Two becomes four
func TestTwo(t *testing.T) {
	check(t, "Double(2)", Double(2), 4)
}
```

`check` is a small helper function from this app: it compares the value your function returned with the expected one and, if they are different, shows both side by side in the test panel. The chapter on packages comes back to tests in more detail; for now, it is enough to know how to read one.
