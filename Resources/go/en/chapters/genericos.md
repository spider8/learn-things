## The same function for several types

Picture a function that says whether a value is in a slice. For `[]int` it is a simple loop; for `[]string`, the same loop with another type; for `[]float64`, again. Before generics, you either copied the function for each type, or used `any` and lost the compiler's checking.

With **type parameters**, the function is written once, with the type as a parameter in square brackets:

```go
func Contains[T comparable](list []T, target T) bool {
	for _, v := range list {
		if v == target {
			return true
		}
	}
	return false
}

fmt.Println(Contains([]int{3, 7, 9}, 7))
fmt.Println(Contains([]string{"go", "rust"}, "zig"))
```

`T` is the type parameter, and `comparable` is the **constraint**: what `T` needs to be able to do. Here, be comparable with `==`, because the loop compares. At the call, the compiler infers `T` from the arguments: `int` in the first one, `string` in the second. And it keeps checking everything: mixing types doesn't compile.

```go,compile_fail,erro:cannot use "seven"
func Contains[T comparable](list []T, target T) bool {
	for _, v := range list {
		if v == target {
			return true
		}
	}
	return false
}

fmt.Println(Contains([]int{3, 7, 9}, "seven"))
```

## Constraints are interfaces

A constraint is an interface. The most open one is `any`, which accepts every type, but for that very reason guarantees no operation beyond assigning and passing along:

```go,compile_fail,erro:cannot use operator
func Max[T any](a, b T) T {
	if a > b {
		return a
	}
	return b
}

fmt.Println(Max(3, 8))
```

Not every type has `>`: a map, for example, doesn't. To compare with `<` and `>`, the standard library has the `cmp.Ordered` constraint, which brings together integers, floating-point numbers and strings:

```go
func Max[T cmp.Ordered](a, b T) T {
	if a > b {
		return a
	}
	return b
}

fmt.Println(Max(3, 8), Max(2.5, -1.0))
fmt.Println(Max("apple", "banana"))
```

This function has been built into the language since Go 1.21: `max(3, 8)` and `min(3, 8)` accept the same types, with no import.

One idea connects `any`, `comparable` and `cmp.Ordered`: a constraint is a **set of types**. It says which types `T` can be, and the function body can only do what **all** of them can do. That is why tightening the constraint **increases** what you can write inside. With `any` everything gets in, and no operation is left that works for all of them:

```figure type-set
Pick the constraint: which types get in, and what the function body can do with them.
```

One case calls for care. Since Go 1.20, `comparable` also accepts `any` and other interfaces, even though the value stored in them may not be comparable. The program compiles, and the problem shows up when it runs:

```go,should_panic
func Contains[T comparable](list []T, target T) bool {
	for _, v := range list {
		if v == target {
			return true
		}
	}
	return false
}

fmt.Println(Contains([]any{1, "go"}, any("go")))
fmt.Println(Contains([]any{[]int{1}}, any([]int{1})))
```

The second one compares two slices hidden in `any`, and the program stops with `comparing uncomparable type []int`.

## A constraint of your own

An interface used as a constraint can list types, separated by `|`. A `~` in front of a type also includes the types defined from it, like a `type Dollars float64`:

```go
type Number interface {
	~int | ~int64 | ~float64
}

func Sum[T Number](values []T) T {
	var total T
	for _, v := range values {
		total += v
	}
	return total
}

type Dollars float64

fmt.Println(Sum([]int{1, 2, 3}))
fmt.Println(Sum([]Dollars{9.90, 0.10}))
```

Now `+` works inside `Sum`, because every type in the list accepts it. And `var total T` creates the zero value of whatever type comes in, be it `0` or `0.0`.

An interface with a type list can only be used as a constraint, never as the type of a variable. An ordinary interface, of methods, works for both: `[T fmt.Stringer]` accepts any type with `String() string`.

## Generic types

Structs can have type parameters too. A stack, written once, can hold anything:

```go
type Stack[T any] struct {
	items []T
}

func (s *Stack[T]) Push(v T) {
	s.items = append(s.items, v)
}

func (s *Stack[T]) Pop() (T, bool) {
	var zero T
	if len(s.items) == 0 {
		return zero, false
	}
	n := len(s.items) - 1
	top := s.items[n]
	s.items[n] = zero
	s.items = s.items[:n]
	return top, true
}

var s Stack[string]
s.Push("a")
s.Push("b")
fmt.Println(s.Pop())
fmt.Println(s.Pop())
fmt.Println(s.Pop())
```

`s.items[n] = zero` looks unnecessary, but it isn't. Cutting the slice erases nothing: the item stays in the array, out of reach for whoever uses the stack, and the garbage collector can't free what it points to. Zeroing the slot before the cut takes care of that.

When you use the type, the parameter goes in square brackets, `Stack[string]`, because there is no argument to infer it from. The methods repeat the parameter in the receiver, `(s *Stack[T])`. Up to Go 1.26, they couldn't have type parameters of their own; Go 1.27 started accepting generic methods, but only in modules that declare that version, which the exercises in this app don't.

## When the type can't be inferred

To find out each type parameter, Go puts the type the function asks for next to the type it was given and works out what is missing for the two to be equal. If the parameter is `[]T` and the argument is `[]string`, `T` is `string`. The same goes when the function is stored in a variable of a known type:

```figure type-inference
Go fills in the type parameters by looking at the arguments, one by one.
```

Where the **result** goes doesn't count. A function that uses its type parameter only in the result needs the type written in the call:

```go,compile_fail,erro:cannot infer T
func Zero[T any]() T {
	var z T
	return z
}

fmt.Println(Zero())
```

With `Zero[int]()` or `Zero[string]()`, the program compiles. Writing `var n int = Zero()` doesn't help: the type is still missing.

## Functions as arguments

Generics go well with functions passed as arguments. A `Map` that transforms each element of a slice has two type parameters, the input one and the output one:

```go
func Map[E, S any](list []E, f func(E) S) []S {
	out := make([]S, 0, len(list))
	for _, v := range list {
		out = append(out, f(v))
	}
	return out
}

names := []string{"ana", "bruno"}
fmt.Println(Map(names, strings.ToUpper))
fmt.Println(Map(names, func(s string) int { return len(s) }))
```

The `slices` and `maps` packages, which you used in earlier chapters, are written exactly like this: `slices.Contains`, `slices.Max` and `maps.Keys` are generic functions from the standard library. The last one returns an iterator, which is the subject of the next chapter.

## When to use them

Generics solve a specific problem: the **same code** repeated for different types, usually with collections (slices, maps, stacks, queues) and operations on them. Before writing one, check whether it already exists in `slices`, `maps` or `cmp`.

When what changes between the types is the **behavior** (each shape computes its area its own way), the tool is an interface of methods, as in the chapter on interfaces. And when there is only one type, a plain function is easier to read. Start without generics and bring them in when the second copy of a function shows up.

Don't count on them for speed. The compiler doesn't make a copy of the function for each type, but one for each **shape in memory**: `float64` and `Dollars`, which is made from it, share the same one, and all pointers share another. When the function needs to know the real type, to call a method, for example, it looks it up in a table that comes along with the arguments. The executable grows little, and the price is that a generic function can be a bit slower than the same one written by hand for a single type.
