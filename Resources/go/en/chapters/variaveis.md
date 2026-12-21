## Declaring with var

The full way to create a variable is with `var`, the name and the type. The type comes **after** the name, the opposite of C and Java:

```go
var age int = 32
var name string = "Rita"
var active bool = true
fmt.Println(name, age, active)
```

When there is an initial value, you can leave the type out, and the compiler infers it from the value. The two lines below create exactly the same kind of variable:

```go
var price float64 = 9.90
var discount = 1.50 // float64, inferred from the value
fmt.Println(price - discount)
```

Several names can be declared together, in a block between parentheses. This is common at the top of a file, for package variables:

```go
var (
	city = "Recife"
	year = 2026
)
fmt.Println(city, year)
```

## The short form

Inside a function, you almost always use the short form, `:=`, which declares and assigns in one go, inferring the type:

```go
name := "Rita"
age := 32
height := 1.68
fmt.Println(name, age, height)
```

Note the difference between `:=` and `=`. The first one **creates** a variable; the second one **changes** the value of one that already exists. Using `:=` with a name that already exists, with no new name on the left side, is an error:

```go,compile_fail,erro:no new variables on left side of :=
counter := 1
counter := 2
fmt.Println(counter)
```

And the short form only exists inside functions. Outside of them, at package level, every line has to start with a keyword (`var`, `const`, `func`, `type`, `import`):

```go,compile_fail,erro:non-declaration statement outside function body
package main

import "fmt"

limit := 10

func main() {
	fmt.Println(limit)
}
```

You can create several variables on the same line, and multiple assignment lets you swap two values without a helper variable, because the right side is fully evaluated before any assignment happens:

```go
a, b := 1, 2
a, b = b, a
fmt.Println(a, b)
```

## The zero value

In Go, there is no such thing as a variable without a value. A variable declared without an initial value gets the **zero value** of its type: `0` for numbers, `false` for `bool`, `""` (empty text) for `string`, and `nil` for pointers, slices, maps and other types you will meet later.

```go
var quantity int
var average float64
var ready bool
var nickname string
fmt.Println(quantity, average, ready)
fmt.Printf("nickname: %q\n", nickname)
```

This removes a whole class of C bugs, where an uninitialized variable holds whatever garbage was in memory. It also makes code shorter: a counter starts at zero without you writing `= 0`.

## The basic types

The types you will use almost all the time:

| Type | What for | Zero value |
|---|---|---|
| `int` | integers in general | `0` |
| `float64` | numbers with decimal places | `0` |
| `string` | text | `""` |
| `bool` | true or false | `false` |

There are fixed-size variations, for when size matters: storing millions of values, talking to a network protocol, reading a file format.

| Family | Types |
|---|---|
| signed integers | `int8`, `int16`, `int32`, `int64`, `int` |
| unsigned integers | `uint8`, `uint16`, `uint32`, `uint64`, `uint` |
| floating point | `float32`, `float64` |
| aliases | `byte` is `uint8`; `rune` is `int32` |

The number is the count of bits. An `int8` goes from -128 to 127, a `uint8` from 0 to 255. Plain `int`, with no number, has the natural size of the machine: 64 bits on any current Mac or PC.

The practical rule is simple: use `int`, `float64`, `string` and `bool`, unless you have a good reason for another type. A "good reason" is something concrete, like a file format that defines a 16-bit field, or an array with millions of values where half the memory makes a difference.

## Static typing

Every variable has a fixed type, decided at compile time. An `int` variable never holds text:

```go,compile_fail,erro:cannot use "three"
var seats int = 3
seats = "three"
fmt.Println(seats)
```

And Go doesn't convert types on its own, not even between numbers. Multiplying an `int` by a `float64` is an error, even when the math looks obvious:

```go,compile_fail,erro:mismatched types int and float64
items := 3
unitPrice := 2.50
fmt.Println(items * unitPrice)
```

Conversion is always explicit, written as if the type were a function: `float64(items)`. Converting from floating point to integer **cuts off** the decimal part, without rounding:

```go
items := 3
unitPrice := 2.50
total := float64(items) * unitPrice
fmt.Println(total)
average := 7.9
fmt.Println(int(average))
```

Dividing two integers gives an integer too, with the decimal part cut off, and `%` gives the remainder. To keep the decimal places, convert **before** dividing:

```go
liters, bottles := 7, 2
fmt.Println(liters/bottles, liters%bottles)
fmt.Println(float64(liters) / float64(bottles))
fmt.Println(-7/2, -7%2)
```

The cut always goes toward zero, and the remainder takes the sign of the number being divided: `-7/2` is `-3`, and `-7%2` is `-1`. That is why the test for an odd number is `n%2 != 0`, not `n%2 == 1`.

It looks like red tape, but each conversion you write is a place where you decided what happens to the decimal places or to a value that doesn't fit. In languages that convert on their own, that decision is hidden and shows up as a strange bug months later.

## Constants

A constant is a fixed value, known at compile time, declared with `const`. It doesn't use `:=` and it can't change:

```go,compile_fail,erro:cannot assign to limit
const limit = 3
limit = 4
fmt.Println(limit)
```

The value of a constant has to be something the compiler can work out: numbers, strings, `true`/`false` and expressions with them:

```go
const secondsPerDay = 60 * 60 * 24
const greeting = "Hello, " + "Go"
fmt.Println(secondsPerDay, greeting)
```

The result of an ordinary function call, which only exists when the program runs, won't do: `const now = time.Now()` doesn't compile.

A constant with no declared type has a curious property: it is just a number, and it gets a type when it is used. That is why the same constant can go into an expression with an `int` and another with a `float64`, with no conversion:

```go
const twice = 2
whole := 21 * twice
decimal := 1.25 * twice
fmt.Println(whole, decimal)
```

The compiler also checks that the value fits in the target type. A number too big for a `uint8`, for example, doesn't even compile:

```go,compile_fail,erro:overflows
var level uint8 = 300
fmt.Println(level)
```

The same value computed while the program runs is not checked: it simply wraps around.

```go
var level uint8 = 250
level += 10
fmt.Println(level)
```

250 plus 10 would be 260, which doesn't fit in the 8 bits of a `uint8`, and what is left is 4. The compiler only catches what it can see: with both constants in the same expression, `uint8(250) + 10`, it would do the sum itself and refuse the program.
