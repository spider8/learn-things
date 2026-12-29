## Declaring a function

A function starts with `func`, followed by the name, the parameters in parentheses and the result type. As with variables, the type comes **after** the name, both for parameters and for the result:

```go
func Area(width int, height int) int {
	return width * height
}

fmt.Println(Area(3, 4))
```

When consecutive parameters have the same type, you can write the type only once, on the last one: `func Area(width, height int) int` is the same function. A function that returns nothing simply declares no result:

```go
func Notice(name string, seats int) {
	fmt.Printf("%s: %d seats left\n", name, seats)
}

Notice("Go Workshop", 3)
```

A call has to pass exactly the arguments the function declares, no more and no less. Go has no optional parameters and no default values: what the signature says is what the call writes. (Functions like `fmt.Println`, which take any number of arguments, are declared in a special way, shown in the chapter on slices.)

```go,compile_fail,erro:not enough arguments in call to Area
func Area(width, height int) int {
	return width * height
}

fmt.Println(Area(3))
```

Functions declared at package level can be called from a point in the file before they appear. The order of declarations in a Go file doesn't matter; only the order of statements inside a function does.

## More than one result

A function can return several values. The result types go in parentheses, and `return` lists the values in the same order:

```go
func Divide(a, b int) (int, int) {
	return a / b, a % b
}

quotient, remainder := Divide(17, 5)
fmt.Println(quotient, remainder)
```

The caller receives all the values at once, with one variable for each. Receiving only one is an error, because the compiler doesn't know which of the two you wanted:

```go,compile_fail,erro:assignment mismatch
func Divide(a, b int) (int, int) {
	return a / b, a % b
}

quotient := Divide(17, 5)
fmt.Println(quotient)
```

To keep one and throw the other away, use the blank identifier, `_`, in place of the variable you don't care about. It receives the value and discards it, and the compiler doesn't complain about an unused variable:

```go
func Divide(a, b int) (int, int) {
	return a / b, a % b
}

_, remainder := Divide(17, 5)
fmt.Println("left over:", remainder)
```

This form is the basis of two patterns you will see in all Go code: returning a value together with a `bool` that says whether it worked, and returning a value together with an `error`. The second one has its own chapter.

## Named results

Results can have names too. In that case they work like local variables, which start with the zero value of their type, and a `return` with nothing after it returns the values they hold at that moment:

```go
func Clock(seconds int) (hours, minutes int) {
	hours = seconds / 3600
	minutes = seconds % 3600 / 60
	return
}

fmt.Println(Clock(7530))
```

The biggest gain is in the signature: `(hours, minutes int)` documents which number is which, and `(int, int)` says nothing. The `return` with no values, the "naked return", is another story. In a five-line function it is harmless, but in a long function the reader has to go back to the top and work out what each name holds at that point. The common advice is to name the results when that helps to understand the signature and, even so, write the values in the `return`: `return hours, minutes`.

Named results also don't mix well with the shadowing from the chapter on conditionals. A `:=` inside a block creates a new variable with the same name, and the compiler rejects a naked return that would return the hidden result:

```go,compile_fail,erro:result parameter total not in scope at return
func Sum(a, b int) (total int) {
	if a > 0 {
		total := a + b
		fmt.Println("partial", total)
		return
	}
	return
}

fmt.Println(Sum(1, 2))
```

## Returning early

Returning early, as in the chapter on conditionals, goes well with several results: the special case returns everything the function promises and leaves. The most common pattern hands over the value together with a `bool` that says whether it is any good:

```go
func Installment(total, count int) (int, bool) {
	if count <= 0 {
		return 0, false
	}
	return total / count, true
}

if amount, ok := Installment(300, 4); ok {
	fmt.Println("installments of", amount)
}
_, ok := Installment(300, 0)
fmt.Println("in zero installments:", ok)
```

The name `ok` for the `bool` that says whether it worked is a convention, and it is worth following: whoever reads `amount, ok :=` already knows what to expect. And notice how well the `if` init statement fits here: `amount` only exists where it makes sense.

## The function gets a copy

In Go, every argument is passed **by value**: the function gets a copy of what was passed, in a variable of its own. Changing the parameter inside the function doesn't change the caller's variable:

```go
func Reset(n int) {
	n = 0
	fmt.Println("inside:", n)
}

x := 7
Reset(x)
fmt.Println("outside:", x)
```

Each call gets its own space on the stack, with its parameters and local variables. In the middle of the call, there are two separate numbers in memory:

```memoria
--- inside Reset, after `n = 0`
main
  x: 7
Reset
  n: 0
```

When `Reset` returns, its space goes away, and the `x` in `main` was never touched. For a function to change a caller's value, the simplest way is to return the new value and let the caller assign it: `x = Double(x)`. The other way is to pass the address of the variable, a pointer, which has its own chapter.

This rule holds for every type, including the bigger ones, like structs, which have their own chapter. It is why a Go function never replaces the value of one of your variables by surprise: without the variable's address, all it has is a copy. Watch out for two types that come later, slices and maps. Their copy is small and points to the same data, so the function can change the elements you see.

## A function that calls itself

A function can call itself, and that is called **recursion**. It is for problems that contain a smaller version of themselves: the factorial of 4 is 4 times the factorial of 3, a folder has other folders inside, a comment has replies that are comments too. Every recursive function has two parts: the **base case**, which answers without calling itself, and the step, which calls itself with a smaller problem.

```go
func Factorial(n int) int {
	if n <= 1 {
		return 1
	}
	return n * Factorial(n-1)
}

fmt.Println(Factorial(4), Factorial(10))
```

There isn't a single `n`. Each call gets its own space on the stack, with its own copy of the parameter, and stays stopped at the multiplication until the next call returns a number. In `Factorial(4)` there are, at one point, four `n`s at the same time, and no multiplication happens before the base case answers:

```figure call-stack
Each call has its own `n` and waits for the one above. The stack grows upwards: step through and watch the results come down.
```

The cost is in those spaces: memory grows with the depth, while a loop that does the same calculation uses a single `n`. Go's stack starts with a few kilobytes and grows when it needs to, so a million nested calls work. The ceiling is 1 GB. Without a base case, or with a step that doesn't make the problem smaller, the function gets there in a few seconds, and the program dies with `goroutine stack exceeds 1000000000-byte limit` and `fatal error: stack overflow`. Nothing in the program can catch that fall.

So, in Go, a loop is usually the first choice when the data is a line, one item after another. Recursion wins when the data is shaped like a tree, like folders inside folders: there the loop would need a hand-made stack, and the one for calls is already there.

## Functions are values

A function is a value like a number or a string: it can go into a variable, be passed as an argument and be returned by another function. A function's type is written with the types of the parameters and of the result, without the names: `func(int) int` is "a function that takes an `int` and returns an `int`".

```go
func Double(n int) int { return n * 2 }

func Square(n int) int { return n * n }

func Apply(f func(int) int, n int) int {
	return f(n)
}

fmt.Println(Apply(Double, 5), Apply(Square, 5))
transform := Square
fmt.Printf("%T %d\n", transform, transform(9))
```

Notice that `Apply(Double, 5)` passes `Double` without parentheses: it is the function itself, not the result of calling it. Passing a function is the way to let the caller decide a piece of the behavior, like the criterion for sorting or what to do with each item in a list.

The zero value of a variable of function type is `nil`, a function that doesn't exist. Calling a `nil` function crashes the program:

```go,should_panic
var compute func(int) int
fmt.Println(compute == nil)
fmt.Println(compute(3))
```

## Anonymous functions

A function doesn't need a name. An **anonymous function** is written right where it is used, with `func`, the parameters and the body:

```go
# func Apply(f func(int) int, n int) int {
# 	return f(n)
# }
#
cube := func(n int) int {
	return n * n * n
}
fmt.Println(cube(3))
fmt.Println(Apply(func(n int) int { return n + 100 }, 5))
```

This is the usual form when the function is small and only makes sense at that spot: giving `func(n int) int { return n + 100 }` a name and declaring it far away would only scatter the code. An anonymous function can also be called right where it is written, with the arguments right after the closing brace:

```go
area := func(width, height int) int {
	return width * height
}(3, 4)
fmt.Println(area)
```

## defer

A `defer` before a call postpones that call until the surrounding function finishes, whether by a `return`, by reaching the end of its body or by a panic, a topic for the chapter on errors:

```go
func Task() {
	fmt.Println("open")
	defer fmt.Println("close")
	fmt.Println("work")
}

Task()
```

The classic use is cleanup: right after opening a file, you write `defer file.Close()`, and the file is closed on every way out of the function, including the early returns. The open and close pair stays together in the code, instead of the close being repeated before each `return`.

Two rules explain all of `defer`'s behavior. The first: with several `defer`s, they run in the **reverse** order they were written, like a stack of plates, where the last one put on is the first one taken off. The second: the arguments of the deferred call are evaluated **at the moment** of the `defer`, not at the end.

```go
func Stack() {
	level := 1
	defer fmt.Println("defer A sees level =", level)
	level = 2
	defer fmt.Println("defer B sees level =", level)
	level = 3
	defer func() {
		fmt.Println("the anonymous function sees level =", level)
	}()
	fmt.Println("end of body")
}

Stack()
```

The first two `defer`s saved the value of `level` at the moment they were written, 1 and 2. The anonymous function takes no argument at all: it reads the variable `level` when it runs, and by the end it holds 3.

```figure defer-stack
Deferred calls stack up with their arguments already computed and come out last to first.
```

What is missing is when, exactly, they run. A `return 21` happens in three beats: first the 21 is written to the function's result, then the deferred calls run, and only then does the function go back to the caller. If the result has a name, a deferred call can change it in that gap. If it doesn't, the `return` has already copied the value, and what the deferred call changes is just a variable about to disappear:

```go
func Named() (r int) {
	defer func() { r *= 2 }()
	return 21
}

func Unnamed() int {
	r := 21
	defer func() { r *= 2 }()
	return r
}

fmt.Println(Named(), Unnamed())
```

The first returns 42, and the second, 21. The chapter on errors uses that gap to turn a panic into an error.

There are two places where `defer` misleads. `os.Exit` ends the program right away, without running any deferred call, and `log.Fatal` calls `os.Exit` inside: the cleanup that depended on the `defer` doesn't happen. And `defer` waits for the end of the **function**, not of the block: in a loop that opens a thousand files with `defer file.Close()`, all thousand stay open until the function ends. The fix is to put the body of the loop in a function of its own, which closes its file on every iteration.

## Closures

An anonymous function sees the variables of the place where it was written, and keeps seeing them after that place has finished. The function together with the variables it keeps is called a **closure**. The classic example is a counter:

```go
func Counter() func() int {
	n := 0
	return func() int {
		n++
		return n
	}
}

next := Counter()
fmt.Println(next(), next(), next())
other := Counter()
fmt.Println(other(), next())
```

`Counter` has already returned when `next()` is called, and even so `n` keeps existing and changing from one call to the next. Each call to `Counter` creates a new `n`, and that is why `other` starts from zero without touching the one in `next`.

Since that `n` has to outlive the end of `Counter`, the compiler doesn't keep it on the stack, which is torn down when the function returns, but on the heap, the memory area the garbage collector manages. The variable `next` holds the address of a pair, the function's code and the address of `n`; the drawing takes a shortcut and connects the two directly. Here `main` is at the top and the newest call goes in below it, the other way around from the `Factorial` stack:

```figure closure-variable
`n` stays alive after `Counter` ends, because the closure points to it.
```

`n` is only freed when no closure points to it anymore. You don't have to ask for any of this: the compiler decides on its own what goes to the heap, and the command `go build -gcflags=-m` shows those decisions if you are curious.

## Functions that return functions

A function that returns another function is a factory: it takes a setting and returns a function ready to use with it.

```go
func Multiplier(factor int) func(int) int {
	return func(n int) int {
		return n * factor
	}
}

triple := Multiplier(3)
fmt.Println(triple(5), triple(10))
fmt.Println(Multiplier(10)(7))
```

`Multiplier(10)(7)` calls the factory and then the function it returned. Turning a function of two parameters, `func(factor, n int) int`, into a chain of functions with one parameter each is what is called **currying**. It is useful when one of the arguments is decided long before the other:

```go
func Discount(percent int) func(price int) int {
	return func(price int) int {
		return price - price*percent/100
	}
}

blackFriday := Discount(30)
fmt.Println(blackFriday(200), blackFriday(90))
```

The discount rule is built once, in one place, and whoever applies it doesn't need to know the percentage: it just gets a `func(int) int`. Note the name `price` in the result type, `func(price int) int`. It is optional and doesn't change the type, but it tells the reader what goes into the returned function.

## Block scope

The chapter on conditionals showed that a name declared between braces only exists until the closing brace. Above functions there is one more level, the **package**: what is declared outside any function is seen by all of them, and lives as long as the program runs.

```go
package main

import "fmt"

var calls int

func Record() {
	calls++
}

func main() {
	Record()
	Record()
	fmt.Println("calls:", calls)
}
```

Package variables are as handy as they are dangerous: any function can change them, and whoever reads a function can't tell what it changes without reading the whole body. Prefer to pass what the function needs as parameters and get the result back from the return; when a function needs to remember something between calls, a closure, like the counter above, keeps the state without exposing it to the whole package.
