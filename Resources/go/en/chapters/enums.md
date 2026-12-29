## Go has no enum

Many languages have an `enum` type for a closed set of values: the days of the week, the states of an order, the colors of a traffic light. Go doesn't. What it has is a combination of three pieces that comes close: a defined type, a block of constants of that type and the `iota` counter.

```go
type Status int

const (
	Pending Status = iota
	Paid
	Shipped
	Delivered
)

fmt.Println(Pending, Paid, Shipped, Delivered)
var s Status = Shipped
fmt.Println(s == Shipped)
```

Inside a `const` block, `iota` is 0 at the first constant and goes up by one on each line of constants; blank lines and comments don't count. Lines without a value repeat the expression of the line before, so `Paid` is `iota` again, now worth 1, and so on. They are all of type `Status`, because the first line states the type and the others inherit it.

## A type of your own protects you

The `Status` type isn't just another name for `int`. A function that takes a `Status` rejects an `int` stored in a variable, and rejects constants from another "enum":

```go,compile_fail,erro:as Status value in argument to Advance
type Status int

const (
	Pending Status = iota
	Paid
)

type Priority int

const High Priority = 2

func Advance(s Status) Status { return s + 1 }

p := High
fmt.Println(Advance(p))
```

The protection has a hole: an **untyped constant**, like the literal `7`, converts to `Status` by itself. `Advance(7)` compiles, even though there is no status 7. That is why functions that take a value from outside (from a file, from a request) check that it is valid.

## A string for each value

When printed, a `Status` is just a number. With a `String() string` method, `fmt` starts using the name, because the type implements the `fmt.Stringer` interface:

```go
type Status int

const (
	Pending Status = iota
	Paid
	Shipped
)

func (s Status) String() string {
	switch s {
	case Pending:
		return "pending"
	case Paid:
		return "paid"
	case Shipped:
		return "shipped"
	}
	return fmt.Sprintf("Status(%d)", int(s))
}

fmt.Println(Paid)
fmt.Printf("order %v since yesterday\n", Shipped)
fmt.Println(Status(9))
```

The case outside the `switch` returns something useful for invalid values, instead of an empty string. And notice the `int(s)` in the `Sprintf`: passing `s` itself with `%d` would work, but with `%v` it would call `String` again, forever.

Written by hand, this `switch` goes stale: someone creates a new constant, forgets about it, and the program starts printing `Status(3)`. In a real project, it is written by `stringer`, a tool from the Go team itself. A `//go:generate stringer -type=Status` comment in the file stores the command, and `go generate` runs it and creates the method from the constants.

## The zero value has a meaning

Every variable of a type starts at the zero value, and for an enum that is the constant worth 0. Choose carefully what goes in the first position. Two common choices: put the natural initial state there, like `Pending`, or reserve it for "not set", so that forgetting to fill in the field becomes visible:

```go
type Color int

const (
	NoColor Color = iota
	Red
	Green
	Blue
)

type Car struct {
	Model string
	Color Color
}

c := Car{Model: "Beetle"}
fmt.Println(c.Color == NoColor)
```

## Skipping values and starting from another number

`iota` is part of an expression like any other. `_` discards a position, and arithmetic changes the sequence:

```go
const (
	_  = iota
	KB = 1 << (10 * iota)
	MB
	GB
)

type Day int

const (
	Sunday Day = iota + 1
	Monday
	Tuesday
)

fmt.Println(KB, MB, GB)
fmt.Println(Sunday, Monday, Tuesday)
```

The convenience has a price. The numbers come from the **position** of the lines, not from their names. Adding a constant in the middle renumbers all the ones below it:

```figure iota-lines
`iota` counts the lines. Insert one in the middle and watch the numbers change.
```

As long as the values only live inside the program, this doesn't matter: it is recompiled as a whole, and everyone agrees. The trouble starts when the number leaves it, for a file, a database or another program. In that case, always add at the end, or write the numbers by hand, without `iota`. Saving the text instead of the number works too.

## Options that combine

When the values can hold at the same time (the permissions of a file, for example), each constant takes one bit, with `1 << iota`, and combinations are made with `|`. To check whether an option is on, use `&`. To turn one off, there is `&^` ("and not"): `mine &^ Write` is `mine` without the `Write` bit. And `^` flips: it turns on what was off and turns off what was on.

```go
type Permission uint8

const (
	Read Permission = 1 << iota
	Write
	Execute
)

func (p Permission) Has(other Permission) bool {
	return p&other != 0
}

mine := Read | Write
fmt.Println(Read, Write, Execute, mine)
fmt.Println(mine.Has(Write), mine.Has(Execute))
```

This `Has` works for one option at a time. With a combination, `mine.Has(Write | Execute)`, it returns `true` if **either** of the two is on, not only when both are. To require all of them, compare with what was asked for: `p&other == other`. The figure starts precisely in a case where the two questions disagree:

```figure bit-flags
Each option is a bit: turn on, combine, clear, and see how having any differs from having all.
```

## Checking a value from outside

An enum that arrives as text (from a configuration file, from a command line) needs to be converted and validated. A map from the text to the value, and an error for whatever isn't in it, covers the case (in a real program, the map would live in a package variable, created only once):

```go
type Level int

const (
	Debug Level = iota
	Info
	Warning
	Error
)

func ParseLevel(text string) (Level, error) {
	levels := map[string]Level{
		"debug": Debug, "info": Info, "warning": Warning, "error": Error,
	}
	l, ok := levels[strings.ToLower(text)]
	if !ok {
		return 0, fmt.Errorf("unknown level: %q", text)
	}
	return l, nil
}

fmt.Println(ParseLevel("WARNING"))
fmt.Println(ParseLevel("panic"))
```

## switch doesn't check for a missing case

The Go compiler doesn't warn you when a `switch` over an enum forgets one of the constants: the forgotten case simply does nothing. Two habits help. Always have a `default` that handles the unexpected value, with an error or an explicit panic. And, in a real project, run a linter like `exhaustive`, which does the check the compiler doesn't.

```go,should_panic
type TrafficLight int

const (
	Green TrafficLight = iota
	Yellow
	Red
)

func Next(t TrafficLight) TrafficLight {
	switch t {
	case Green:
		return Yellow
	case Yellow:
		return Red
	case Red:
		return Green
	default:
		panic(fmt.Sprintf("invalid traffic light: %d", int(t)))
	}
}

fmt.Println(Next(Red))
fmt.Println(Next(TrafficLight(5)))
```
