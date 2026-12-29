## A contract of methods

The previous chapter ended with a problem: an `Employee` is not a `Person`, and a function that asks for a `Person` doesn't accept another type. Often, though, a function doesn't care about the type of what it receives, only about what it can do. A function that adds up areas only needs each thing to be able to tell its area.

An **interface** describes exactly that: a list of methods. Any type that has those methods can be used where the interface is asked for.

```go
type Shape interface {
	Area() float64
}

type Rectangle struct {
	Width, Height float64
}

func (r Rectangle) Area() float64 {
	return r.Width * r.Height
}

type Circle struct {
	Radius float64
}

func (c Circle) Area() float64 {
	return math.Pi * c.Radius * c.Radius
}

func TotalArea(a, b Shape) float64 {
	return a.Area() + b.Area()
}

total := TotalArea(Rectangle{Width: 3, Height: 2}, Circle{Radius: 1})
fmt.Printf("%.2f\n", total)
```

`TotalArea` knows nothing about rectangles or circles. It receives two `Shape` values, calls `Area` on each one, and the type of the value that arrived decides which code runs. Tomorrow, a `Triangle` with an `Area() float64` method works with it without changing a line.

## Implicit implementation

Notice what is missing from the example: nowhere does it say that `Rectangle` implements `Shape`. In Java or C#, a class declares the interfaces it implements; in Go, there is no such declaration. A type satisfies an interface simply by having its methods, with the same names and the same types.

The consequence is that the two sides don't need to know each other. A package can define an interface that types written before it, in other packages, already satisfy. And whoever writes a type doesn't need to foresee every interface it will someday fit.

The check still happens at compile time. Using as a `Shape` a type without the `Area` method, or with an `Area` of a different signature, is an error, and the message says what is missing:

```go,compile_fail,erro:does not implement Shape (missing method Area)
type Shape interface {
	Area() float64
}

type Square struct {
	Side float64
}

func (s Square) Perimeter() float64 {
	return 4 * s.Side
}

var sh Shape = Square{Side: 2}
fmt.Println(sh)
```

When a type exists precisely to satisfy an interface, one line at package level makes the compiler check it right at the declaration, and not only on the day someone tries to use it: `var _ Shape = Square{}`. The value goes to the blank identifier and is discarded; what matters is the error, if there is one.

## Two halves: the type and the value

A variable of type `Shape` has to be able to hold a rectangle now and a circle later, and they take different sizes. Go solves this with a value of fixed size, two words of memory, 16 bytes on a 64-bit computer. The first half says what the **type** of the thing inside is. The second points to the **value**. An interface with nothing inside has both empty, and that is what `nil` means for it:

```figure interface-pair
Assign to `f` and watch both halves. It is only `nil` when both are empty.
```

Storing a value in an interface **copies** it, like any assignment: `f` keeps its own rectangle, and changing the variable it came from afterwards doesn't touch the copy. The rest of the chapter uses these two halves. Finding the type inside is reading the first one, comparing two interfaces is comparing both, and calling a method is using the first to find the code and the second to find the data.

In an interface with methods, the first half points to a table that Go builds once for each pair of interface and type. It says the type and holds the address of each method the interface asks for. Calling `f.Area()` means reading the address of `Area` in the table and calling what is there, with the value as the receiver:

```figure dynamic-dispatch
The same line calls two different functions. The table inside the interface says which.
```

The cost is one extra read and a jump to an address that is only known at that moment. What can weigh more is what the compiler no longer does: without knowing which function will run, it usually can't replace the call with the function's body, and the copy stored in the interface often goes to the heap. You only notice this in a loop that runs millions of times; in the rest of the program, choose the interface for clarity.

## One type, many interfaces

Since nothing is declared, a type can satisfy as many interfaces as it likes, as long as it has the methods of each one:

```go
type Shape interface {
	Area() float64
}

type Outline interface {
	Perimeter() float64
}

type Square struct {
	Side float64
}

func (s Square) Area() float64      { return s.Side * s.Side }
func (s Square) Perimeter() float64 { return 4 * s.Side }

var sh Shape = Square{Side: 3}
var o Outline = Square{Side: 3}
fmt.Println(sh.Area(), o.Perimeter())
```

Through `sh`, only the `Area` method is available, even though the stored value has others: the interface is the lens through which the value is seen. An interface can also embed others, the way a struct embeds structs: `type Figure interface { Shape; Outline }` asks for both methods.

## Small interfaces

The most used interfaces in the standard library have a single method. Two of them show up in almost every Go program:

```go,ignore
// From the fmt package: anything that can describe itself as text.
type Stringer interface {
	String() string
}

// From the io package: anything you can write bytes to.
type Writer interface {
	Write(p []byte) (n int, err error)
}
```

`fmt` checks whether the value it is about to print satisfies `Stringer` and, if it does, uses the `String` method instead of the default format. One method is all it takes for a type of yours to show up the right way in every `Println`, `Printf` with `%v` and `Sprint`:

```go
type Celsius float64

func (c Celsius) String() string {
	return fmt.Sprintf("%.1f °C", float64(c))
}

temperature := Celsius(21.5)
fmt.Println("now:", temperature)
fmt.Printf("%v and %v\n", temperature, Celsius(-3))
```

`io.Writer` is the interface of everything that receives data: a file, the screen, a network connection, a block of memory, a compressor. The `[]byte` in the signature is a sequence of bytes, a slice, which has its own chapter. Functions like `fmt.Fprintln` write to any `io.Writer`, and that is why the same formatting code works for the screen and for a file:

```go
fmt.Fprintln(os.Stdout, "os.Stdout is an io.Writer")
fmt.Fprintf(os.Stdout, "%d items\n", 3)
```

The smaller the interface, the more types satisfy it and the more useful it is. An interface with ten methods describes, in practice, a single type, and abstracts nothing. In Go, the convention is to give one-method interfaces names ending in *-er*: `Stringer`, `Writer`, `Reader`.

## Names in the parameters

The methods of an interface can have named or unnamed parameters, and to the compiler it makes no difference. To the reader, the difference is big:

```go,ignore
type Schedule interface {
	Book(string, string, int) bool
}

type Schedule interface {
	Book(patient, doctor string, minutes int) bool
}
```

In the first form, you have to guess which string is which and what the number measures. The second documents the interface without a single comment. The names don't force the types that satisfy it to use the same ones; they are there for whoever reads it and whoever will implement it.

## Finding the type inside

The first half of an interface knows the type of what is inside, and you can ask. To get the concrete value back, you use a **type assertion**, `x.(T)`, in its two-result form, `v, ok := x.(T)`:

```go
# type Shape interface {
# 	Area() float64
# }
#
# type Rectangle struct {
# 	Width, Height float64
# }
#
# func (r Rectangle) Area() float64 { return r.Width * r.Height }
#
# type Circle struct {
# 	Radius float64
# }
#
# func (c Circle) Area() float64 { return 3.14 * c.Radius * c.Radius }
#
var sh Shape = Rectangle{Width: 2, Height: 5}
if r, ok := sh.(Rectangle); ok {
	fmt.Println("it's a rectangle of width", r.Width)
}
c, ok := sh.(Circle)
fmt.Println(c, ok)
```

When the type matches, `ok` is true and `r` is the whole `Rectangle`, with all its fields, and not just the `Shape` lens. When it doesn't match, `ok` is false and the first result comes with the zero value of the requested type. It is the same "value, ok" pattern from the chapter on functions.

The assertion also exists with a single result, `r := sh.(Rectangle)`. In that form, a wrong type has no `ok` to report it, and the program panics:

```go,should_panic
var value any = "forty-two"
n := value.(int)
fmt.Println(n + 1)
```

Use the short form only when a different type would be a programming error, something that should never happen. In any other situation, ask for the `ok`.

Another **interface** can go in place of the type, and then the question changes: instead of "are you a `Rectangle`?", it is "do you have these methods too?". That is how `fmt` finds out whether the thing it is about to print can describe itself:

```go
type Celsius float64

func (c Celsius) String() string { return fmt.Sprintf("%.1f °C", float64(c)) }

func Show(v any) {
	if s, ok := v.(fmt.Stringer); ok {
		fmt.Println("has String:", s.String())
		return
	}
	fmt.Println("default format:", v)
}

Show(Celsius(21.5))
Show(21.5)
```

## The type switch

When there are several possible types, a chain of assertions gets repetitive. The **type switch** tests them all at once, with the keyword `type` in place of the assertion's type:

```go
func Describe(v any) string {
	switch x := v.(type) {
	case int:
		return fmt.Sprintf("the integer %d, whose double is %d", x, x*2)
	case string:
		return fmt.Sprintf("the string %q, with %d bytes", x, len(x))
	case bool, float64:
		return fmt.Sprintf("a %T", x)
	default:
		return "something I don't know"
	}
}

fmt.Println(Describe(21))
fmt.Println(Describe("café"))
fmt.Println(Describe(2.5))
fmt.Println(Describe(Describe))
```

Inside each `case` with a single type, `x` already has that type: in the `case int`, you can do math with it. In a `case` with several types, like `bool, float64`, `x` keeps the interface type, because the compiler doesn't know which of the two arrived. And there is a `case nil`, which catches the interface with nothing inside; without it, a `nil` falls into `default`.

```figure type-switch
Which case catches each value, and what type `x` has inside it.
```

A type switch is the right tool when the possible types are few and known, as when handling the values of a JSON document. When the list of `case`s grows with every new type, it is a sign that the behavior should be a method of an interface, and each type should take care of its own.

## any

An interface with no methods at all, `interface{}`, is satisfied by every type, since every type has at least zero methods. It is so common that it got a short name, `any`, which is exactly the same type:

```go
var anything any
anything = 42
fmt.Printf("%v %T\n", anything, anything)
anything = "now it's text"
fmt.Printf("%v %T\n", anything, anything)
```

That is how `fmt.Println` accepts values of any type: its parameters are `any`. The price is that an `any` offers no methods at all. To do anything with the value besides passing it along, you need an assertion or a type switch, and the check the compiler would have done becomes a check at run time. Use `any` when the type really can be anything, as in printing; when the function needs something specific, an interface with the right methods lets the compiler work for you.

Two interface values are equal when both halves are equal: the same type **and** the same value. The number 1 stored as an `int` is different from the 1 stored as a `float64`. And there are types that can't be compared, like slices, which come later. With one of them inside, `==` compiles, because the compiler doesn't know what will arrive, and panics when it runs:

```go,should_panic
var a, b any = 1, 1.0
fmt.Println(a == b)
a, b = []int{1}, []int{1}
fmt.Println(a == b)
```

## The nil interface

The zero value of an interface is `nil`: no type and no value inside. Comparing it with `nil` works, but calling a method on a `nil` interface crashes the program, because there is no code to call:

```go,should_panic
type Shape interface {
	Area() float64
}

var sh Shape
fmt.Println(sh == nil)
fmt.Println(sh.Area())
```

There is a famous trap tied to this, which depends on pointers, the topic of a chapter of their own. An interface is only `nil` when it has no type **and** no value. An interface that holds a `nil` pointer of some type has a type inside, and so it is not `nil`:

```go
type Shape interface {
	Area() float64
}

type Square struct {
	Side float64
}

func (s *Square) Area() float64 { return s.Side * s.Side }

var s *Square
var sh Shape = s
fmt.Println(s == nil, sh == nil)
```

The pointer is `nil`, but the first half of the interface holds the type `*Square`, as in the fourth button of the figure with the two halves, and `sh == nil` is false. The classic case is a function that returns an interface and, on one of its paths, returns a `nil` pointer stored in a variable of a concrete type: the caller checks `!= nil`, thinks it got something, and the program crashes right after. The chapter on errors comes back to this, because `error` is an interface.

## Good practices

A few rules of thumb sum up how interfaces are usually used in Go.

**Accept interfaces, return structs.** A function that receives an interface accepts any type that has the methods it needs, including types that don't exist yet and fake types, written only for tests. A function that returns the concrete type gives the caller access to everything the type has, and not just the slice of it that the interface shows.

**The interface belongs to the user.** In Java, the interface is usually written next to the class that implements it. In Go, since implementation is implicit, the interface works better in the package that **calls** the methods, and describes only what that package needs. A reporting package that only writes text asks for an `io.Writer`, not the whole file type.

**Don't write the interface before you need it.** With a single type, an interface is one more level to read with no gain at all. It shows up naturally when a second type with the same behavior appears, or when a test needs to swap out a piece.

**Keep them small.** One or two methods. If a function needs more, maybe it is doing too much.
