## Arrays have a fixed size

An array is a sequence of values of the same type with a size that is part of the type: `[3]int` and `[4]int` are different types. The size is decided at compile time and never changes.

```go
var grades [3]int
grades[0] = 7
grades[2] = 10
fmt.Println(grades, len(grades))

colors := [3]string{"red", "green", "blue"}
fmt.Println(colors[1])
```

A constant index outside the array doesn't even compile:

```go,compile_fail,erro:out of bounds
days := [7]string{}
fmt.Println(days[7])
```

Arrays are values: assigning an array to another variable, or passing it to a function, copies every element. In practice, almost nobody uses arrays directly. They exist as the memory underneath **slices**, which are what you will use all the time.

## Slices

A slice is a window over an array: the type `[]int`, with no number between the brackets, has a size that changes while the program runs. A slice literal looks like an array literal without the size:

```go
fruits := []string{"apple", "grape", "pear"}
fmt.Println(fruits, len(fruits))
fruits[1] = "kiwi"
fmt.Println(fruits)
```

Inside, a slice is a small struct with three fields: a pointer to the array, the length (`len`, how many elements it shows) and the capacity (`cap`, how many fit in the array from the start of the window).

```memoria
main
  fruits: -> a  len 3, cap 3
heap
  a: [apple kiwi pear]
```

An index beyond the length, computed while the program runs, is a panic:

```go,should_panic
fruits := []string{"apple", "grape", "pear"}
i := len(fruits)
fmt.Println(fruits[i])
```

## Slicing

The expression `s[i:j]` creates a new slice that shows the elements from `i` up to `j`, not including `j`. Either one can be left out: `s[:2]` goes from the start up to 2, `s[1:]` goes from 1 to the end.

```go
grades := []int{7, 9, 4, 10}
fmt.Println(grades[1:3], grades[:2], grades[2:])
```

Slicing **doesn't copy** anything. The new slice points to the same array, and a change made through it shows up in the original:

```go
grades := []int{7, 9, 4, 10}
middle := grades[1:3]
middle[0] = 0
fmt.Println(grades, middle, len(middle), cap(middle))
```

```memoria
main
  grades: -> a  len 4, cap 4
  middle: -> a[1]  len 2, cap 3
heap
  a: [7 0 4 10]
```

The capacity of `middle` is 3, not 2: it goes from the start of the window to the end of the array underneath. That is why `middle[:3]` is valid, and shows the 10 again.

```figure slice-window
Drag the edges of the slice. `len` is the window; `cap` goes to the end of the array.
```

## make and the zero value

To create a slice of a known size, use `make`, with the length and, if you want, the capacity:

```go
score := make([]int, 3)
buffer := make([]byte, 0, 64)
fmt.Println(score, len(score), cap(score))
fmt.Println(len(buffer), cap(buffer))
```

The zero value of a slice is `nil`: no array underneath, with length and capacity zero. A `nil` slice works with `len`, `range` and `append`, so you almost never need to create an empty one on purpose:

```go
var names []string
fmt.Println(names == nil, len(names))
for _, n := range names {
	fmt.Println("never runs", n)
}
names = append(names, "Ana")
fmt.Println(names)
```

An empty literal, `[]int{}`, also has length 0 and behaves the same, but it isn't `nil`: comparing it with `nil` gives `false`. So, to find out whether a slice is empty, ask `len(s) == 0`, which works for both.

## append

`append` adds elements at the end and returns the resulting slice. Always keep the result, usually in the same variable:

```go
stack := []int{1, 2}
stack = append(stack, 3)
stack = append(stack, 4, 5)
more := []int{6, 7}
stack = append(stack, more...)
fmt.Println(stack)
```

What `append` does depends on the capacity. If there is still room, it writes into the same array and returns a longer slice over it. If there isn't, it allocates a bigger array, copies everything there and returns a slice over the new array. The old array is left for the garbage collector, if nobody else points to it.

```figure slice-append
Press the button until space runs out: the header starts pointing to a new array.
```

```go
x := []int{1, 2, 3}
y := append(x, 4)
y[0] = 100
fmt.Println(x, y, cap(x), cap(y))
```

Here `x` had capacity 3, `append` needed a new array, and changing `y[0]` doesn't affect `x`.

Swapping arrays costs a full copy, so the new array comes with slack. Up to 256 elements the capacity doubles; from there on the step shrinks little by little, down to about 1.25 times, and the result is rounded to one of the block sizes the allocator has. In a loop that starts from a `nil` slice, the capacities are 4, 8, 16, 32, 64, 128, 256, 512, 848 and 1280 (1, 2 and 4 at the start, if the slice leaves the function). A thousand `append`s use ten arrays and copy 1,868 elements, fewer than two per element: that is why it is cheap on average, and expensive in one unlucky call.

```figure append-growth
Capacity grows in steps, and the total copied stays at a few copies per element.
```

These numbers are from Go 1.27 and change between versions; count on the steps, not on the values. When you already know how many elements are coming, `make([]int, 0, 1000)` reserves everything at once: no swaps, no copies, and the same loop takes half the time.

Now the dangerous case: when there is spare capacity, two slices created with `append` from the same base write to the **same place**:

```go
base := make([]int, 3, 5)
a := append(base, 4)
b := append(base, 9)
fmt.Println(a, b)
```

```figure shared-append
Two `append`s on the same base: when there's room, the second overwrites the first.
```

The second `append` wrote 9 in the same position where the first one had written 4. The rule that avoids this: after `append`, use only the slice it returned, not the original.

With a piece of another slice, even that isn't enough. The piece has spare capacity, and `append` writes over whatever comes after it. A third number when slicing, `s[i:j:k]`, limits the capacity to `k-i`, and forces `append` to copy:

```go
grades := []int{7, 9, 4, 10}
two := append(grades[:2], 0)
fmt.Println(grades, two)

grades = []int{7, 9, 4, 10}
two = append(grades[:2:2], 0)
fmt.Println(grades, two)
```

In the first case, the 4 in `grades` became 0. In the second, `grades` was left alone.

## Looping with range

`for range` over a slice gives you the index and a **copy** of the element:

```go
prices := []float64{4.5, 12, 0.75}
total := 0.0
for i, p := range prices {
	fmt.Printf("%d: %.2f\n", i, p)
	total += p
}
fmt.Printf("total: %.2f\n", total)
```

Since the element is a copy, changing it doesn't change the slice. To change it, use the index:

```go
prices := []float64{10, 20}
for _, p := range prices {
	p *= 2
	_ = p
}
fmt.Println(prices)
for i := range prices {
	prices[i] *= 2
}
fmt.Println(prices)
```

The expression after `range` is computed only once, before the first iteration. With a slice, what gets saved is the header: the number of iterations is the length at the start, even if the body calls `append`, and elements changed along the way do show up. With an array, what gets saved is a copy of the whole thing, and the changes don't show up:

```go
array := [3]int{1, 2, 3}
for _, n := range array {
	array[2] = 10
	fmt.Print(n, " ")
}
slice := []int{1, 2, 3}
for _, n := range slice {
	slice[2] = 10
	fmt.Print(n, " ")
}
```

The array gives `1 2 3`, and the slice, `1 2 10`.

## Functions with a variable number of arguments

A last parameter with `...` before the type accepts any number of arguments, which arrive as a slice. That is how `fmt.Println` works:

```go
func Sum(numbers ...int) int {
	total := 0
	for _, n := range numbers {
		total += n
	}
	return total
}

fmt.Println(Sum(), Sum(1, 2), Sum(4, 5, 6))
values := []int{10, 20, 30}
fmt.Println(Sum(values...))
```

To pass a slice you already have, put `...` after it.

## Slices passed to functions

A slice passed to a function is copied, but the copy is only the three-field struct: the array underneath is the same. That is why the function can change the elements, but an `append` inside it doesn't show up for the caller, because it changes the length of the copy:

```go
func Clear(s []int) {
	for i := range s {
		s[i] = 0
	}
}

func Grow(s []int) {
	s = append(s, 99)
	_ = s
}

v := []int{1, 2, 3}
Clear(v)
Grow(v)
fmt.Println(v)
```

When the function needs to grow the slice, it returns the new slice, just like `append` itself does.

## Real copies and the slices package

`copy(dst, src)` copies elements from one slice to another and returns how many it copied (the smaller of the two lengths). For an independent copy, create the destination with the right size:

```go
original := []int{3, 1, 2}
duplicate := make([]int, len(original))
copy(duplicate, original)
duplicate[0] = 100
fmt.Println(original, duplicate)
```

The standard library's `slices` package has the everyday operations, ready and tested:

```go
v := []int{5, 2, 8, 2}
fmt.Println(slices.Contains(v, 8), slices.Index(v, 2))
sorted := slices.Clone(v)
slices.Sort(sorted)
fmt.Println(v, sorted, slices.Max(v))
```

`slices.Clone` also solves a memory problem. A small piece points to the whole array, and as long as the piece exists the whole array stays in memory. A function that reads a 50 MB file and returns `data[:3]` holds on to the 50 MB because of three bytes; if it returns `slices.Clone(data[:3])`, the collector frees the rest. Strings work the same way, and for them there is `strings.Clone`.

To take elements out of the middle, `slices.Delete(s, i, j)` pulls the ones that come after to the left and returns the shorter slice. It works on the array itself, and zeroes the places left over at the end:

```go
letters := []string{"a", "b", "c", "d", "e"}
shorter := slices.Delete(letters, 1, 2)
fmt.Printf("%q\n%q\n", shorter, letters)
```

In older code you will see `append(letters[:1], letters[2:]...)`, which makes the same change without zeroing the leftovers: the `"e"` would stay repeated at the end of the array. Either way, whoever still uses `letters` sees the list shuffled. If the original has to stay intact, clone it first.

## Slices of slices

The element type can be another slice, which gives you a grid whose rows have independent sizes:

```go
grid := make([][]string, 3)
for i := range grid {
	grid[i] = make([]string, 3)
	for j := range grid[i] {
		grid[i][j] = "."
	}
}
grid[1][1] = "X"
for _, row := range grid {
	fmt.Println(strings.Join(row, " "))
}
```

Each row is a slice of its own, with its own array. That is why each one needs its own `make`: creating only the outer slice leaves the rows `nil`.
