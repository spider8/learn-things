## if without parentheses

Go's `if` drops the parentheses around the condition and requires the braces, even when the body is a single line:

```go
temperature := 31
if temperature > 30 {
	fmt.Println("hot")
} else if temperature < 15 {
	fmt.Println("cold")
} else {
	fmt.Println("pleasant")
}
```

The `else` goes on the same line as the brace that closes the previous block. That is not a style preference: because of the automatic semicolon rule, an `else` at the start of the next line is a syntax error.

The comparisons are the usual ones (`==`, `!=`, `<`, `<=`, `>`, `>=`), and the logical operators are `&&` (and), `||` (or) and `!` (not). `&&` and `||` stop as soon as the result is decided: in `a && b`, if `a` is false, `b` is never evaluated.

```go
age := 17
allowed := true
if age >= 18 || allowed {
	fmt.Println("you may come in")
}
if !(age >= 18) {
	fmt.Println("under age")
}
```

That stop is good for protecting one expression with another. Below, the division only happens when `n` is not zero. With the order swapped, `total/n > 10 && n != 0`, the program would divide by zero before checking, and die right there:

```go
total, n := 100, 0
if n != 0 && total/n > 10 {
	fmt.Println("high average")
} else {
	fmt.Println("nothing to divide")
}
```

## Only bool

The condition of an `if` has to be a `bool`. In C, a non-zero number counts as true; in JavaScript and Python, so does a non-empty string. In Go, neither does:

```go,compile_fail,erro:non-boolean condition in if statement
stock := 3
if stock {
	fmt.Println("in stock")
}
```

Write the comparison you mean: `if stock > 0`. It is a little longer and much clearer. Whoever reads it doesn't need to remember whether zero, an empty string or an empty list count as false.

## The init statement

The `if` accepts a short statement before the condition, separated by a semicolon. It is the natural place to compute a value that only matters for the decision:

```go
price := 80
if discounted := price * 9 / 10; discounted < 75 {
	fmt.Println("cheap:", discounted)
} else {
	fmt.Println("still expensive:", discounted)
}
```

The variable created there exists inside the `if` and its `else` branches, and goes away when the `if` ends. Using it afterwards is an error:

```go,compile_fail,erro:undefined: discounted
price := 80
if discounted := price * 9 / 10; discounted < 75 {
	fmt.Println("cheap")
}
fmt.Println(discounted)
```

That is an advantage: a name that only serves one decision doesn't hang around in the rest of the function, where it could be used by mistake. You will see this form all the time with errors, in the pattern `if err := do(); err != nil { ... }`.

## Blocks and scope

The rule holds for any pair of braces: a variable declared inside a block only exists inside it. And an inner block can declare a name that already exists outside, creating a **new** variable that hides the outer one until the block ends:

```go
total := 10
if total > 5 {
	total := 0 // another variable, which only exists in here
	total++
	fmt.Println("inside:", total)
}
fmt.Println("outside:", total)
```

This shadowing with `:=` is a classic trap: the intent was to change the outer `total`, and `:=` created another one. Inside a block, when the goal is to change a variable that already exists, use `=`.

```figure shadowing-scopes
One character decides which `total` changes. Compare `:=` and `=`.
```

The compiler gives no warning, because both forms are valid, and neither does `go vet`. The clue is usually a value that changes inside the block and is back to what it was after it.

## switch

`switch` compares a value against a series of cases and runs the first one that matches. In Go, unlike C and Java, **only** the chosen case runs: you don't need a `break` at the end of each one, and a case can list several values separated by commas:

```go
day := "Saturday"
switch day {
case "Saturday", "Sunday":
	fmt.Println("weekend")
case "Friday":
	fmt.Println("almost there")
default:
	fmt.Println("weekday")
}
```

`default` runs when no case matches, and you can leave it out. Repeating the same value in two cases is a compile error, `duplicate case`: the second one would never run.

With no value after the word `switch`, each `case` is a full condition, and the first true one wins. It is the clean way to write a chain of `if`/`else if`:

```go
score := 82
switch {
case score >= 90:
	fmt.Println("A")
case score >= 75:
	fmt.Println("B")
case score >= 60:
	fmt.Println("C")
default:
	fmt.Println("D")
}
```

The order of the cases matters: with 82, the first true case is `score >= 75`. If it came before `score >= 90`, a 95 would also land on B. Once a case wins, the ones below it aren't even evaluated, which matters when a `case` calls a function.

```figure switch-walk
Move the value and swap the cases: the first true one wins.
```

When you really want to carry on into the next case, there is the `fallthrough` keyword, which jumps to the body of the next case **without testing** its condition. It is rare, and a case with several values is almost always a better fit.

```go
n := 1
switch n {
case 1:
	fmt.Println("one")
	fallthrough
case 2:
	fmt.Println("two, or fell through to here")
case 3:
	fmt.Println("three")
}
```

## Returning early

A style you will see in almost all Go code is to handle the special cases first, each with a `return`, and leave the main path at the end, with no indentation. Compare:

```go,ignore
// With nested ifs, the main path gets buried.
func Shipping(weight int, city string) int {
	if weight > 0 {
		if city == "Recife" {
			return 10
		} else {
			return 25
		}
	} else {
		return 0
	}
}

// Returning early, each special case is one line and the end is the common case.
func Shipping(weight int, city string) int {
	if weight <= 0 {
		return 0
	}
	if city == "Recife" {
		return 10
	}
	return 25
}
```

Both do the same thing, but the second one reads from top to bottom, like a list of rules. When an `if` ends with `return`, the `else` after it is unnecessary, and linters like `revive` (and reviewers) ask you to remove it.
