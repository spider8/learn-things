## An address

Every variable lives somewhere in memory. A **pointer** is a value that holds that place, the address of another variable. The `&` operator takes the address; the type of a pointer to `int` is `*int`; and the `*` operator in front of a pointer reaches the value it points to:

```go
x := 10
p := &x
fmt.Println(*p)
*p = 20
fmt.Println(x)
```

```memoria
main
  x: 20
  p: -> main.x
```

Changing `*p` changed `x`, because both are the same place. The `*` has two roles that get mixed up at first: in a type (`*int`), it means "pointer to"; in an expression (`*p`), it means "the value pointed to by".

## Why they exist

In Go, everything is passed by **value**: a function receives a copy of the argument. That is great for reasoning (the function doesn't touch what you passed), but sometimes you want it to do just that:

```go
func Double(n int) {
	n *= 2
}

func DoubleInPlace(n *int) {
	*n *= 2
}

v := 5
Double(v)
fmt.Println(v)
DoubleInPlace(&v)
fmt.Println(v)
```

```memoria
--- inside DoubleInPlace
main
  v: 10
DoubleInPlace
  n: -> main.v
```

The function received a copy of the **address**, and through the address it changed the original. Those are the two reasons to use a pointer: the function needs to change the caller's value, or the value is big and copying it on every call would be wasteful.

## nil and the panic

The zero value of a pointer is `nil`: it points to nothing. Following a `nil` pointer is the most famous panic in Go:

```go,should_panic
var p *int
fmt.Println(p == nil)
fmt.Println(*p)
```

A function that receives a pointer and might get a `nil` one checks before using it. Often, though, the best way out is not to use a pointer: a value is never `nil`.

## new and the address of a literal

`new(T)` creates a variable of type `T` with the zero value and returns its address. More common is taking the address of a struct literal directly:

```go
type Point struct{ X, Y int }

counter := new(int)
*counter++
p := &Point{X: 1, Y: 2}
p.X = 10
fmt.Println(*counter, *p)
```

Notice `p.X`: with a pointer to a struct, Go follows the pointer on its own, and you don't need to write `(*p).X`.

Since Go 1.26, `new` also takes a value in place of the type: `new(42)` creates an `int` that already starts at 42 and returns its address. Like every change to the language, this only holds in modules that declare `go 1.26` or later; in this app's exercises, which declare `go 1.25`, the compiler refuses it.

And it is safe to return the address of a local variable. In C, that would be a pointer to memory that has already been freed; in Go, the compiler notices that the variable is still used after the function ends and puts it on the heap, where the garbage collector takes care of it:

```go
type Point struct{ X, Y int }

func NewPoint(x, y int) *Point {
	p := Point{X: x, Y: y}
	return &p
}

a := NewPoint(3, 4)
fmt.Println(a.X, a.Y)
```

## Pointer receivers

The chapter on structs showed methods with value receivers, which receive a copy of the struct. A method that needs to **change** the struct uses a pointer receiver, `(a *Account)`:

```go
type Account struct{ Balance int }

func (a Account) DepositIntoCopy(v int) { a.Balance += v }

func (a *Account) Deposit(v int) { a.Balance += v }

account := Account{}
account.DepositIntoCopy(50)
fmt.Println(account.Balance)
account.Deposit(50)
fmt.Println(account.Balance)
```

Notice that `account.Deposit(50)` worked without `&`: Go takes the address on its own to call a pointer method. For that, the value has to be **addressable**, which means it has a fixed place whose address can be taken: a variable, one of its fields or a slice element. A map element and the result of a function don't have one, and there the call doesn't compile.

The rule of thumb: if any method of the type needs a pointer, make **all** of them use a pointer. Mixing them confuses readers and breaks interface implementation, as the next section shows.

## Pointers and interfaces

The type that implements an interface is the type that has the methods. If `Deposit` has a `*Account` receiver, the one that has that method is `*Account`, not `Account`:

```go,compile_fail,erro:method Deposit has pointer receiver
type Depositor interface{ Deposit(int) }

type Account struct{ Balance int }

func (a *Account) Deposit(v int) { a.Balance += v }

var d Depositor = Account{}
d.Deposit(10)
```

The reason: an `Account` stored in an interface is a copy, and a method that changes the copy would fool the caller. Pass the address, `var d Depositor = &Account{}`, and the program compiles.

## Slices, maps and pointers

Slices and maps already carry a pointer inside (the previous chapters drew it), and that is why a function can change their elements without receiving a `*[]int` or a `*map`. A pointer to a slice only shows up when the function needs to replace the caller's whole slice, for example to do an `append` the caller can see; and even then, Go style prefers returning the new slice.

## Value or pointer?

There is no single rule, but these criteria cover almost every case:

- **Does it need to change?** Pointer receiver and parameter.
- **Is it big?** A struct with dozens of fields, copied in a hot loop, is worth a pointer. A struct with two or three fields isn't: copying is cheap, and the value stays on the stack, with no work for the garbage collector.
- **Can it be missing?** A pointer can be `nil` to say "there is none". But a second `bool` or `error` result usually makes that clearer.
- **Does it have a `sync.Mutex` inside?** Always a pointer: copying a lock breaks the lock, and `go vet` warns you.

When in doubt, start with values. They are easier to reason about, and the profiler will show later whether any copy really weighs.
