## A single loop

Go has a single word for loops: `for`. There is no `while` and no `do ... while`; the forms that other languages keep apart are variations of the same `for`. The best known one has three parts, separated by semicolons: what runs before the first iteration, the condition tested before each iteration, and what runs at the end of each iteration.

```go
for i := 1; i <= 3; i++ {
	fmt.Println("round", i)
}
```

As with `if`, there are no parentheses around the three parts, and the braces are required. The variable created in the first part only exists inside the loop.

The `i++` deserves a comment. In Go, `++` and `--` are **statements**, not expressions: they change the variable and return nothing. That is why there is no `++i`, and an `i++` can't show up in the middle of an expression or an assignment:

```go,compile_fail,erro:syntax error
i := 0
next := i++
fmt.Println(next)
```

It looks like a small restriction, and it is on purpose: in C, expressions like `a[i++] = i` have results that are hard to predict, and Go simply doesn't let you write them.

## Just the condition

Any of the three parts can be left out. Without the first and the last, only the condition is left, and `for` plays the role of other languages' `while`: it repeats while the condition is true.

```go
n := 1000
divisions := 0
for n > 1 {
	n /= 2
	divisions++
}
fmt.Println(divisions, "divisions by 2 to get to", n)
```

This form is the natural one when you don't know in advance how many iterations there will be, only when to stop. The condition still has to be a `bool`, like the one in an `if`: `for n` doesn't compile.

## No condition

With none of the three parts, `for` repeats forever. The way out is a `break`, which ends the loop, or a `return`, which ends the whole function:

```go
func FirstDivisor(n int) int {
	d := 2
	for {
		if n%d == 0 {
			return d
		}
		d++
	}
}

fmt.Println(FirstDivisor(91), FirstDivisor(97))
```

Notice that the function doesn't need a `return` after the loop: the compiler knows that a `for` with no condition and no `break` never ends, and so the end of the body can't be reached.

An endless loop by mistake, with a condition that never becomes false, hangs the program. In this app, a program that runs longer than 5 seconds is stopped, and a test that takes longer than 3 seconds counts as a failure. When that happens, check that the variable in the condition changes on every iteration, and in the right direction.

## continue and break

Inside a loop, `continue` skips the rest of the current iteration and moves to the next one, and `break` leaves the loop for good:

```go
for i := 1; i <= 10; i++ {
	if i%3 == 0 {
		continue // multiples of 3 are left out
	}
	if i > 8 {
		break // from here on, nothing matters
	}
	fmt.Print(i, " ")
}
fmt.Println()
```

In the three-part `for`, `continue` still runs the last part: the `i++` happens, and the loop doesn't get stuck on the same number.

```figure for-anatomy
The path of each iteration, and where `continue` and `break` jump to.
```

`continue` works well as the "return early" from the chapter on conditionals, only for one iteration: the cases you don't care about are discarded at the top, and the real work stays at the end of the body, with no indentation.

## Loops inside loops

A loop can have another one inside it. The inner one runs all its iterations on each iteration of the outer one:

```go
for row := 1; row <= 3; row++ {
	for col := 1; col <= 4; col++ {
		fmt.Printf("%4d", row*col)
	}
	fmt.Println()
}
```

A `break` or a `continue` always refers to the innermost loop it is in. To leave both loops at once, give the outer one a **label**, a name followed by a colon, and use that name in the `break`:

```go
search:
for a := 1; a <= 9; a++ {
	for b := a; b <= 9; b++ {
		if a*b == 24 && a+b == 10 {
			fmt.Println("found:", a, b)
			break search
		}
	}
}
```

Without the label, the `break` would only leave the inner loop, and the search would carry on with the next `a`. Labels are rare in Go and don't need to show up outside this kind of case. When you want to leave several levels, the clearest option is often to put the loops in a function of their own and use `return`.

There is one case where the label is almost required: a `break` inside a `switch`, even if the `switch` is inside a `for`, only leaves the `switch`. To leave the loop from a `case`, you need the label, or a `return`.

## Counting with range

To repeat something a fixed number of times, Go 1.22 brought a shorter form: `for i := range n` runs `n` iterations, with `i` going from `0` to `n-1`.

```go
for i := range 4 {
	fmt.Print(i, " ")
}
fmt.Println()
for range 3 {
	fmt.Print("hi ")
}
fmt.Println()
```

When the iteration number doesn't matter, you can leave the variable out, as in the second loop. `i` has the type of the number after `range`: with `range 4`, it is an `int`.

`range` also walks over slices, maps and channels, which come in chapters of their own, and even over functions written for it, the topic of the chapter on iterators. The most common one, for now, is text.

## Walking through a string

The chapter on formatting showed that a `string` is a sequence of bytes, and that an accented letter takes more than one. A three-part `for` with `s[i]` goes byte by byte, and splits accented letters in half. `for range` over a `string` goes **rune** by **rune**: on each iteration, it returns the byte position where the rune starts and the rune itself.

```go
for i, r := range "café au lait" {
	fmt.Printf("%d:%c ", i, r)
}
fmt.Println()
```

The `é` in "café" starts at position `3` and also takes `4`, which is why the next position is `5`. The rune always comes whole.

```figure range-over-string
The same text walked byte by byte and rune by rune.
```

When you only care about the rune, replace the position with `_`. A variable declared in the `for` and never used is an error, like any other:

```go
phrase := "crème brûlée"
letters := 0
for _, r := range phrase {
	if r != ' ' {
		letters++
	}
}
fmt.Println(letters, "letters in", len(phrase), "bytes")
```

And `for i := range s`, with a single variable, gives only the positions. If the text has bytes that don't form valid UTF-8, `range` hands you the special rune `U+FFFD`, the diamond with a question mark, in place of each broken byte, and moves on.

## A new variable on every iteration

Since Go 1.22, the variable of a `for` is **new on every iteration**: each iteration has its own copy of `i`, which starts with the value the previous one left. Before that, there was a single variable for the whole loop, and any closure created inside the loop saw that same variable, which by the end held the last number.

```go
var first func() int
for i := 0; i < 3; i++ {
	if i == 0 {
		first = func() int { return i }
	}
}
fmt.Println(first())
```

Today the program prints `0`: the closure kept the `i` from the first iteration, which never changed. Up to Go 1.21, it printed `3`, the value of the single variable after the last iteration. It was one of the most common mistakes in the language, especially with goroutines created inside loops, and the change came to get rid of it.

```figure loop-variable
Two functions and the `i` each one kept, under the new rule and the old one.
```

The rule follows the version declared in the module's `go.mod`, not the version of the installed compiler. The exercise modules in this app declare `go 1.25`, and every new project starts with a recent version. But when you read old code, remember that it may have been written with the other rule in mind, with lines like `i := i` inside the loop, which make no difference today.
