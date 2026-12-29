## An address

Every variable lives somewhere in memory. A **pointer** is a value that holds that place, the address of another variable. The `&` operator takes the address; the type of a pointer to `int` is `*int`; and the `*` operator in front of a pointer reaches the value it points to:

```go
x := 10
p := &x
fmt.Println(*p)
*p = 20
fmt.Println(x)
```

Changing `*p` changed `x`, because both are the same place:

```figure pointer-steps
A pointer is a variable whose value is an address. Follow the arrow.
```

The `*` has two roles that get mixed up at first: in a type (`*int`), it means "pointer to"; in an expression (`*p`), it means "the value pointed to by".

Two pointers can be compared with `==`, and what is compared is the **address**, not what is there. And there is no arithmetic with pointers: in C, `p++` moves to the next position in memory; in Go, it doesn't compile. A pointer always points to a real variable or to nothing.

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

The function received a copy of the **address**, and through the address it changed the original. That is the first reason to use a pointer: the function needs to change the caller's value. The second is to avoid copying a big value on every call, and it matters less than it seems, as the section on the stack and the heap shows.

## nil and the panic

The zero value of a pointer is `nil`: it points to nothing. Following a `nil` pointer is the most famous panic in Go:

```go,should_panic
var p *int
fmt.Println(p == nil)
fmt.Println(*p)
```

A function that receives a pointer and might get a `nil` one checks before using it. Often, though, the best way out is not to use a pointer: an `int`, a string or a struct is never `nil`.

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

And it is safe to return the address of a local variable. In C, that would be a pointer to memory that has already been freed; in Go, the compiler notices that the variable is still in use after the function ends, and keeps it somewhere that outlives the function. The section on the stack and the heap shows how:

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

A method with a pointer receiver can even be called on a `nil` pointer. The call works, because the receiver is just one more parameter; the panic only comes if the method reads a field. Some types use this to give `nil` a useful behavior:

```go
type List struct {
	Value int
	Next  *List
}

func (l *List) Size() int {
	if l == nil {
		return 0
	}
	return 1 + l.Next.Size()
}

var empty *List
fmt.Println(empty.Size(), (&List{1, &List{2, nil}}).Size())
```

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

The specification sums this up in the **method set** of each type. The one of `Account` has only the methods with an `Account` receiver. The one of `*Account` has both kinds, because from a pointer you can always get to the value. The call `account.Deposit(50)` in the previous section doesn't contradict the rule: it is shorthand for `(&account).Deposit(50)`, and it only exists because `account` is a variable. Inside the interface there is no variable:

```figure method-set
Which one satisfies the interface: three combinations compile, one doesn't.
```

## Slices, maps and pointers

Slices and maps already carry a pointer inside (the previous chapters drew it), and that is why a function can change their elements without receiving a `*[]int` or a `*map`. A pointer to a slice only shows up when the function needs to replace the caller's whole slice, for example to do an `append` the caller can see; and even then, Go style prefers returning the new slice.

The danger is in keeping the address of an **element**. When the slice grows, `append` may copy everything to a new array, and the pointer stays on the old one:

```go
type Card struct{ Name string }

cards := []Card{{"Ana"}}
p := &cards[0]
cards = append(cards, Card{"Bia"})
p.Name = "Zoe"
fmt.Println(cards[0].Name, p.Name)
```

```memoria
main
  cards: -> new len 2, cap 2
  p: -> old[0]
heap
  old: ["Zoe"]
  new: ["Ana" "Bia"]
```

Nothing failed, and the change was lost. Keep the index, not the pointer, or use a `[]*Card`, where what gets copied is the address of each card.

## Stack or heap

A variable can live in two places. The **stack** holds the variables of the functions in progress: each call gets a frame, and when it returns the whole frame goes away at once, for free. The **heap** holds what has to outlive the call. Nothing goes away by itself there: someone has to find out when a value is no longer used, and in Go that someone is the garbage collector.

The compiler chooses, not you. It analyzes the program to find out whether the variable's address can be used after the function returns, in what is called *escape analysis*. If it can prove that it can't, the variable stays on the stack. If it can't prove it, the variable goes to the heap. Neither `&` nor `new` decides anything:

```figure escape-analysis
`&` doesn't send a variable to the heap. Outliving its function does.
```

You can ask the compiler what it decided. The `-m` option does that. For a file with four small functions, this is the answer, with the number of each line:

```
$ go build -gcflags=-m .
./main.go:13:2: moved to heap: p
./main.go:24:7: &Point{...} does not escape
./main.go:30:9: func literal escapes to heap
./main.go:34:11: make([]int, 3) does not escape
```

The first line is the variable whose address was returned. The second, a `&Point{…}` used only inside the function, which stays on the stack despite the `&`. The third, a returned closure, which also takes the variable it captures to the heap. The argument of a `fmt.Println` usually escapes, because it becomes an `any` and the compiler doesn't know what will be done with it.

The difference has a price. On an M4 Pro, passing a 24-byte struct by value takes 1.8 nanoseconds; creating the same struct on the heap and returning the pointer takes 5.8, and still leaves work for the collector. That is why replacing a small value with a pointer "to avoid a copy" often makes the program **slower**.

It is the compiler's decision, which changes from one version to the next and never changes the result of the program. Write the clearest code, and only look at the output of `-m` when a measurement shows that allocations matter.

## Value or pointer?

There is no single rule, but these criteria cover almost every case:

- **Does it need to change?** Pointer receiver and parameter.
- **Is it big?** A struct with dozens of fields, copied in a hot loop, is worth a pointer. A struct with two or three fields isn't: copying is cheap, and the value stays on the stack.
- **Can it be missing?** A pointer can be `nil` to say "there is none". But a second `bool` or `error` result usually makes that clearer.
- **Does it have a `sync.Mutex` inside?** Always a pointer: copying a lock breaks the lock, and `go vet` warns you.

When in doubt, start with values. They are easier to reason about, and the profiler will show later whether any copy really weighs.
