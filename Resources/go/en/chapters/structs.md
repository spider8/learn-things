## Grouping fields

Up to now, each variable held a single thing: a number, a piece of text, a `bool`. A **struct** brings several of them together in a new type, with a name for each part. A book has a title, an author and a page count, and passing all three around together, as three loose parameters, quickly gets confusing. With a struct, the book becomes a single value:

```go
type Book struct {
	Title  string
	Author string
	Pages  int
}

b := Book{Title: "Vidas Secas", Author: "Graciliano Ramos", Pages: 176}
fmt.Println(b.Title, "has", b.Pages, "pages")
b.Pages = 180
fmt.Println(b)
```

The declaration `type Book struct { ... }` creates the type, and each line inside it is a **field**, with a name and a type. The value is created with a **literal**, the type name followed by the fields in braces, and each field is read or changed with a dot: `b.Title`.

The capital letter rule from the first chapter applies to fields too: `Title` can be used from outside the package, and a field called `title` only from inside. The examples in this chapter use capitals because that is what you will see in most library types.

In other people's code, you will often see a text in backquotes after a field's type. It is a **tag**:

```go
type Book struct {
	Title string `json:"title"`
	Pages int    `json:"pages"`
}

fmt.Println(Book{Title: "Vidas Secas", Pages: 176})
```

The compiler keeps the tag next to the field and does nothing with it. The ones that read it, while the program runs, are packages like `encoding/json`, which uses that name in the file instead of `Title`. The chapter on reading and writing shows it in use.

## Literals and the zero value

In a literal with field names, the order doesn't matter, and the fields left out get the zero value of their type. A variable declared without a value is a struct with every field at its zero value:

```go
type Book struct {
	Title  string
	Author string
	Pages  int
}

draft := Book{Title: "Untitled"}
var empty Book
fmt.Printf("%+v\n", draft)
fmt.Printf("%+v\n", empty)
```

The `%+v` verb shows the field names along with the values, and it is the quickest way to inspect a struct. The `%v` verb, which `Println` uses, shows only the values, in declaration order.

You can also write the literal without the names, with the values in field order: `Book{"Vidas Secas", "Graciliano Ramos", 176}`. It works, but it is fragile. If someone adds a field to the struct, all those literals stop compiling, and if someone swaps two fields of the same type, they keep compiling with the values swapped. For types from other packages, `go vet` complains about this form. Always prefer the names.

## Structs inside structs

A field's type can be another struct. An order has a delivery address, and the address has a street, a number and a city:

```go
type Address struct {
	Street string
	Number int
	City   string
}

type Order struct {
	Code     int
	Delivery Address
}

o := Order{
	Code:     4021,
	Delivery: Address{Street: "Rua da Aurora", Number: 52, City: "Recife"},
}
fmt.Println(o.Delivery.City)
o.Delivery.Number = 54
fmt.Printf("%+v\n", o)
```

Access chains the dots: `o.Delivery.City`. Notice also the comma after the last field of the literal, before the closing brace: in a literal written over several lines it is required, because of the same automatic semicolon rule that forces the brace of an `if` to stay on the same line.

## Anonymous structs

When a grouping is used in only one place, the struct doesn't need a name. An **anonymous struct** is declared and filled in at once:

```go
point := struct {
	X, Y int
}{X: 3, Y: 4}
fmt.Println(point.X*point.X + point.Y*point.Y)
```

As with function parameters, consecutive fields of the same type can share the type, as in `X, Y int`. Anonymous structs show up a lot in tests, to build a list of cases, and to read JSON whose shape only matters to one function. Outside those cases, a named type usually makes the code clearer, and it can have methods, which an anonymous struct can't.

## Embedding a struct

A field can be declared with only its type, without a name. That is an **embedded** field, and its fields become accessible directly through the outer struct, as if they belonged to it. They are said to be **promoted**:

```go
type Person struct {
	Name  string
	Email string
}

type Employee struct {
	Person
	Department string
}

e := Employee{
	Person:     Person{Name: "Ana", Email: "ana@example.com"},
	Department: "Finance",
}
fmt.Println(e.Name, e.Department)
fmt.Println(e.Person.Email)
```

The embedded field is named after its type: `e.Person` is the whole struct, and `e.Name` is a shortcut for `e.Person.Name`. If the outer struct has a field with the same name as a promoted field, the outer one wins, and the inner one is still reachable through the full path.

```figure method-promotion
Where Go looks for each name: the outer struct first, then the embedded ones.
```

In a literal, up to Go 1.26, the embedded field had to be filled in through the type name, as in the example above. Go 1.27 started accepting promoted fields directly in the literal, but only in modules that declare that version. The exercises in this app declare `go 1.25`, and here the compiler still refuses:

```go,compile_fail,erro:promoted field
type Person struct {
	Name string
}

type Employee struct {
	Person
	Department string
}

e := Employee{Name: "Ana", Department: "Finance"}
fmt.Println(e.Name)
```

Embedding looks like inheritance, but it isn't. An `Employee` **has** a `Person` inside; it **is not** a `Person`. A function that asks for a `Person` doesn't accept an `Employee`, and you have to pass the right part, `e.Person`:

```go,compile_fail,erro:cannot use e
type Person struct {
	Name string
}

type Employee struct {
	Person
	Department string
}

func Greet(p Person) string {
	return "Hello, " + p.Name
}

e := Employee{Person: Person{Name: "Ana"}, Department: "Finance"}
fmt.Println(Greet(e))
```

What lets you treat different types the same way, in Go, is interfaces, the topic of the next chapter.

## Methods

A **method** is a function tied to a type. It is declared like an ordinary function, with one extra parameter, the **receiver**, in parentheses before the name:

```go
type Rectangle struct {
	Width, Height int
}

func (r Rectangle) Area() int {
	return r.Width * r.Height
}

func (r Rectangle) Square() bool {
	return r.Width == r.Height
}

room := Rectangle{Width: 4, Height: 5}
fmt.Println(room.Area(), room.Square())
```

The call uses the dot, `room.Area()`, and inside the method the receiver `r` is the value it was called on. The receiver name is usually short, one or two letters taken from the type, and the same in every method of the type.

The receiver `r Rectangle` is a **value** receiver: like any parameter, it is a copy. A method like this can read the fields freely, but whatever it changes stays in the copy:

```go
type Product struct {
	Name  string
	Price int
}

func (p Product) Raise(amount int) {
	p.Price += amount
	fmt.Println("inside the method:", p.Price)
}

coffee := Product{Name: "coffee", Price: 5}
coffee.Raise(10)
fmt.Println("after:", coffee.Price)
```

In the middle of the call, there are two structs in memory, each in its own stack frame, the caller's on top and the method's below:

```figure receiver-copy
The method works on a copy, which is gone when it returns.
```

For a method to change the original struct, the receiver has to be a **pointer**, written with an asterisk before the type. The chapter on pointers explains what happens underneath; for now, it is enough to recognize the shape:

```go
type Counter struct {
	Total int
}

func (c *Counter) Add() {
	c.Total++
}

var visits Counter
visits.Add()
visits.Add()
fmt.Println(visits.Total)
```

Methods are not exclusive to structs: any type declared in the package can have methods, including a type made from a number, like `type Celsius float64`. And the methods of an embedded struct are promoted along with the fields: if `Person` has a `Signature` method, `e.Signature()` works on an `Employee`.

## Comparing structs

Two structs of the same type can be compared with `==` and `!=`, and they are equal when all their fields are equal, one by one:

```go
type Point struct {
	X, Y int
}

a := Point{X: 1, Y: 2}
b := Point{X: 1, Y: 2}
c := Point{X: 2, Y: 1}
fmt.Println(a == b, a == c)
```

This only works when every field can be compared. Numbers, strings, `bool` and other comparable structs can; functions, slices and maps can't. A struct with one of those fields doesn't accept `==`, and the compiler tells you beforehand:

```go,compile_fail,erro:cannot be compared
type Button struct {
	Label   string
	OnClick func()
}

a := Button{Label: "Save"}
b := Button{Label: "Save"}
fmt.Println(a == b)
```

A field of an interface type, the topic of the next chapter, escapes that check, because the compiler doesn't know what will be in there. The `==` compiles, and if both sides hold a value that can't be compared, the program panics when it gets to that line.

## Structs in memory

A struct's fields sit side by side in memory, in the order they were declared. But not necessarily packed together: the processor reads an 8-byte number faster when it starts at an address that is a multiple of 8, and the compiler inserts empty bytes, the **padding**, to keep each field aligned. That is why the order of the fields changes the size of the struct:

```go
type Scattered struct {
	Active  bool
	Balance int64
	Paused  bool
}

type Compact struct {
	Balance int64
	Active  bool
	Paused  bool
}

fmt.Println(unsafe.Sizeof(Scattered{}), unsafe.Sizeof(Compact{}))
```

The same three fields take 24 bytes in one order and 16 in the other. In the first one, `Active` alone leaves 7 empty bytes before `Balance`, and `Paused` leaves another 7 at the end, because the size of the whole struct is also rounded up to a multiple of 8: that way, in a list of structs, the next one also starts aligned. In the second one, the two `bool` fields share the same leftover space.

The rule holds for any type. A number or a `bool` starts at a multiple of its own size: 4 for an `int32`, 1 for a `bool`, which fits anywhere. And the whole struct follows the most demanding of its fields. If the biggest one is an `int32`, everything turns around 4, not 8. Here is the same struct with one more field, a 4-byte `Level`:

```figure struct-padding
Reorder the fields and see where Go puts empty bytes.
```

`unsafe.Sizeof` is computed by the compiler and is only for looking. In practice, the rule is to write the fields in the order that makes the code clearest, and only reorder them, from largest to smallest, when millions of copies of the struct go into memory and measuring shows it is worth it.

## The empty struct

A struct with no fields at all, `struct{}`, is a valid type, and its value, `struct{}{}`, takes zero bytes:

```go
type Signal struct{}

fmt.Println(unsafe.Sizeof(Signal{}), unsafe.Sizeof(struct{}{}))
```

It looks useless, but it shows up whenever only the presence of something matters, not a value. A map from `string` to `struct{}` works as a set of strings without spending memory on the values, and a channel of `struct{}` sends notifications without carrying data. Both uses come back in the chapters on maps and channels. A type without fields can also have methods, and it is a common way to group behavior that doesn't need to store anything.
