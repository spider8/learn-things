## An error is a value

Go has no exceptions. A function that can fail returns, along with the result, a value of type `error`, almost always as the last result. The caller checks that value right away:

```go
age, err := strconv.Atoi("42")
if err != nil {
	fmt.Println("not a number:", err)
	return
}
fmt.Println("a year from now:", age+1)
```

When it works, `err` is `nil` and the result is valid. When it fails, `err` says what happened and the result shouldn't be used: it is almost always the zero value of its type, but nothing guarantees that. `Atoi` itself returns zero for text that isn't a number, and the largest `int` for a number that doesn't fit:

```go
n, err := strconv.Atoi("4x2")
fmt.Println(n)
fmt.Println(err)
n, err = strconv.Atoi("99999999999999999999")
fmt.Println(n)
fmt.Println(err)
```

The repeated `if err != nil` is the trademark of Go code, and at first it looks verbose. The advantage is that every point where something can fail is visible when you read it: there is no `throw` hidden three calls down that skips half the function. And since the error is an ordinary value, you can store it, compare it, wrap it and pass it along like any other.

## The error interface

The `error` type is an interface built into the language, with a single method:

```go,ignore
type error interface {
	Error() string
}
```

Any type with an `Error() string` method is an error. `fmt.Println` calls that method to show the error, which is why printing an `err` shows the message.

The simplest way to create an error is with the `errors` package, or with `fmt.Errorf`, which builds the message like `Sprintf`:

```go
func Divide(a, b int) (int, error) {
	if b == 0 {
		return 0, errors.New("division by zero")
	}
	return a / b, nil
}

fmt.Println(Divide(10, 2))
_, err := Divide(1, 0)
fmt.Println(err)
failure := fmt.Errorf("spot %d doesn't exist", 7)
fmt.Println(failure)
```

By convention, an error message starts with a lowercase letter and doesn't end with a period: it usually shows up in the middle of another sentence, as in `opening the file: permission denied`.

## Don't ignore the error by accident

Discarding an error with `_` compiles, but it hides the failure. Here the value left over is the zero value of the type, and the program goes on as if nothing had happened:

```go
quantity, _ := strconv.Atoi("three")
fmt.Println("buying", quantity, "items")
```

The compiler doesn't force you to handle the error. It only helps when you use the result: to keep the number you have to receive both values, and writing `_` is an explicit decision, which stays in the code for whoever reviews it. Use it only when the failure really is impossible or irrelevant, and preferably with a comment saying why.

A call alone on its line, though, throws away everything the function returns, the error included, with no warning at all:

```go
os.Remove("file-that-does-not-exist.txt")
fmt.Println("removed?")

if err := os.Remove("file-that-does-not-exist.txt"); err != nil {
	fmt.Println(err)
}
```

`go vet` doesn't complain either. Many projects use `errcheck`, a separate tool that points out these lines.

## Custom error types

When the caller needs to know more than the message, create a type. A struct with an `Error` method holds the details of the failure:

```go
type BalanceError struct {
	Balance   int
	Requested int
}

func (e BalanceError) Error() string {
	return fmt.Sprintf("insufficient balance: have %d, requested %d",
		e.Balance, e.Requested)
}

func Withdraw(balance, amount int) (int, error) {
	if amount > balance {
		return balance, BalanceError{Balance: balance, Requested: amount}
	}
	return balance - amount, nil
}

_, err := Withdraw(50, 80)
fmt.Println(err)
```

The function returns `error`, not `BalanceError`: callers handle every error the same way, and the ones that need the details can ask for them, as the section on `errors.As` shows further on.

## Wrapping with %w

An error that travels up through several functions gains context in each one. The `%w` verb of `fmt.Errorf` wraps the original error inside the new one, without losing the inner one:

```go
func ReadAge(text string) (int, error) {
	n, err := strconv.Atoi(text)
	if err != nil {
		return 0, fmt.Errorf("reading the age: %w", err)
	}
	return n, nil
}

_, err := ReadAge("4x2")
fmt.Println(err)
```

The final message reads like a trail, from the most general to the most specific. That is the pattern in Go code: each layer says what it was trying to do, and the original cause stays at the end.

With `%v` instead of `%w`, the message comes out the same, but the inner error becomes just text. The difference shows up in the next section.

Wrapping is also a promise. With `%w`, the caller can ask about the inner error and starts to depend on it: the day you swap the library that produced it, that person's code breaks. When the inner error is a detail of yours, which may change, use `%v`, and only the message goes out.

And handle each error only once. Either the function logs it and deals with the situation, or it returns it with context to the caller. Logging **and** returning makes the same failure show up once per layer in the log, as if there were several.

## errors.Is and errors.As

Some errors are fixed values, exported by a package to be compared against: `io.EOF`, `strconv.ErrSyntax`, `os.ErrNotExist`. These are **sentinel errors**. To ask whether an error is one of them, even when wrapped, use `errors.Is`, which unwraps layer by layer:

```go
_, err := strconv.Atoi("4x2")
wrapped := fmt.Errorf("reading the age: %w", err)
asText := fmt.Errorf("reading the age: %v", err)
fmt.Println(errors.Is(wrapped, strconv.ErrSyntax))
fmt.Println(errors.Is(asText, strconv.ErrSyntax))
```

The `%v` lost the link to the original error: the message is the same, but `errors.Is` no longer finds anything inside. Underneath, wrapping means keeping one error in a field of the other, and searching means following those fields until it finds something or runs out:

```figure error-chain
`errors.Is` walks down layer by layer. Swap one `%w` for `%v` and the chain breaks.
```

For an error type, like `BalanceError`, the question is a different one: "is this error of that type? If it is, give me the details". That is `errors.As`, which takes the address of a variable of the type you are looking for (the `&` is a topic for the chapter on pointers) and fills it in:

```go
type BalanceError struct{ Balance, Requested int }

func (e BalanceError) Error() string { return "insufficient balance" }

err := fmt.Errorf("paying the bill: %w", BalanceError{Balance: 50, Requested: 80})
var be BalanceError
if errors.As(err, &be) {
	fmt.Println("short by", be.Requested-be.Balance)
}
```

The type of the variable has to be exactly the one the function returned. An error returned as `&BalanceError{...}` has the type `*BalanceError`, and looking for `BalanceError` doesn't find it.

Comparing with `==` only works with the exact error, unwrapped. Prefer `errors.Is` and `errors.As` whenever the error may have passed through other functions.

An error can also wrap several. `errors.Join` joins the ones it gets, drops the `nil`s and returns `nil` if none is left; `fmt.Errorf` accepts more than one `%w` in the same message. `errors.Is` and `errors.As` look in all of them. It is good for checking a whole form and returning every failure at once:

```go
package main

import (
	"errors"
	"fmt"
)

var ErrName = errors.New("the name is missing")
var ErrAge = errors.New("the age is negative")

func Check(name string, age int) error {
	var nameErr, ageErr error
	if name == "" {
		nameErr = ErrName
	}
	if age < 0 {
		ageErr = ErrAge
	}
	return errors.Join(nameErr, ageErr)
}

func main() {
	err := Check("", -1)
	fmt.Println(err)
	fmt.Println(errors.Is(err, ErrAge), Check("Ana", 30) == nil)
}
```

Go 1.26 brought a shorter form, `errors.AsType`, which does away with the variable declared beforehand: `if be, ok := errors.AsType[BalanceError](err); ok { ... }`. The type in square brackets is a type parameter, a topic for the chapter on generics. This app's modules declare `go 1.25`: here it does run, if the installed Go is 1.26 or newer, but `go vet` warns that `errors.AsType` needs a module that declares `go 1.26`.

## A nil error that isn't nil

The chapter on interfaces warned about a trap: an interface holding a `nil` pointer is not `nil`. Since `error` is an interface, errors are where it shows up most. All it takes is a function that keeps the error in a variable of the concrete type and returns it at the end:

```go
type FieldError struct{ Field string }

func (e *FieldError) Error() string { return "empty field: " + e.Field }

func Validate(name string) error {
	var failure *FieldError
	if name == "" {
		failure = &FieldError{Field: "name"}
	}
	return failure
}

err := Validate("Ana")
fmt.Println(err == nil)
```

The name isn't empty, and `failure` is still a `nil` pointer. But `return failure` stores it in an `error` interface, which now carries the type `*FieldError`, and the caller sees an error where there was none. The way out is never to go through the concrete type: declare the variable as `error` or, simpler, return a literal `nil` on the path that worked, and `&FieldError{...}` straight from the `return` on the path that failed.

## Panic

Some failures are not expected errors but defects in the program: an index out of bounds, an integer division by zero, a `nil` pointer being used. In those cases Go **panics**: it stops the current function, runs its pending `defer`s, does the same with each function that called it and, if nobody stops it, ends the program with the message and the line where it happened.

```go,should_panic
func Average(sum, count int) int {
	return sum / count
}

fmt.Println(Average(30, 3))
fmt.Println(Average(0, 0))
```

You can also call `panic` directly. The rule of thumb is: `panic` is for what should never happen, a situation that points to a bug. Invalid user input, a file that doesn't exist and a server that is down are normal situations, and they become an `error`.

```go,should_panic
func Month(number int) string {
	if number < 1 || number > 12 {
		panic(fmt.Sprintf("month %d doesn't exist", number))
	}
	return "ok"
}

fmt.Println(Month(3))
fmt.Println(Month(13))
```

## recover

A `defer` can stop a panic with `recover`, which returns the value passed to `panic`. `recover` only has an effect when the deferred function calls it directly, and execution doesn't go back to the point of the panic: the function that has the `defer` ends there, and its caller carries on normally.

```go
func Safe(f func()) (problem string) {
	defer func() {
		if r := recover(); r != nil {
			problem = fmt.Sprint(r)
		}
	}()
	f()
	return ""
}

fmt.Printf("%q\n", Safe(func() { fmt.Println("all good") }))
fmt.Printf("%q\n", Safe(func() { panic("something broke") }))
```

`Safe` works because the result has a name. As the chapter on functions showed, deferred calls run before the function goes back, and the `defer` can still write to `problem`; in the case of the panic, the `return ""` at the end never runs.

```figure panic-unwind
The panic goes down the stack running deferred calls, until someone recovers or the program ends.
```

Not everything can be caught. `recover` only sees a panic of its own goroutine, the thread of execution it runs in, a topic for the chapter on channels. And it doesn't work for the runtime's fatal errors, like the stack that overflowed or the program where everyone waits forever: those end the process on the spot, without running any deferred call.

This exists for boundaries: a web server uses `recover` so that the panic of one request doesn't bring down the others. In everyday code, it is almost never the right tool. If the failure is expected, return an `error`.
