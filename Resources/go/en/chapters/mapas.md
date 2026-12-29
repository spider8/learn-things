## Key and value

A map associates keys with values: the type `map[string]int` holds numbers indexed by strings. A literal lists the pairs, and access uses brackets, as with a slice:

```go
ages := map[string]int{
	"Ana":   31,
	"Bruno": 27,
}
ages["Carla"] = 45
fmt.Println(ages["Ana"], len(ages))
```

Assigning to a key that already exists replaces the value; assigning to a new key creates the pair. `delete` removes a key, and doesn't complain if it isn't there:

```go
stock := map[string]int{"coffee": 3, "bread": 10}
stock["coffee"] = 2
delete(stock, "bread")
delete(stock, "cake")
fmt.Println(stock)
```

`fmt` prints maps with their keys in order, so the output is predictable. The map itself has no order at all, as the section on looping shows.

## The key that isn't there

Reading a key that isn't in the map is neither an error nor a panic: it returns the zero value of the value type. That is handy for counting, but it doesn't tell "the key is zero" apart from "the key doesn't exist". For that there is the second form of reading, which also returns a `bool`:

```go
grades := map[string]int{"Ana": 0}
fmt.Println(grades["Ana"], grades["Bruno"])

grade, ok := grades["Bruno"]
fmt.Println(grade, ok)
if _, ok := grades["Ana"]; ok {
	fmt.Println("Ana took the test")
}
```

The name `ok` is a convention, and the shape `if v, ok := m[k]; ok` shows up all the time in Go code.

## Counting with a map

Since a missing key is worth zero, counting occurrences takes one line: `m[k]++` works even the first time `k` shows up.

```go
text := "round the rugged rock the ragged rascal ran"
count := map[rune]int{}
for _, letter := range text {
	if letter != ' ' {
		count[letter]++
	}
}
fmt.Println(count['r'], count['o'], count['z'])
```

The second most common use is the **set**: a map where all that matters is whether the key is there. Go has no type of its own for it. With `map[string]bool`, reading is asking, because a missing key is worth `false`:

```go
orders := []string{"coffee", "cake", "coffee", "juice", "cake", "coffee"}
seen := map[string]bool{}
for _, o := range orders {
	if seen[o] {
		continue
	}
	seen[o] = true
	fmt.Println(o)
}
```

In other people's code you will also see `map[string]struct{}`, with `seen[o] = struct{}{}` to store and `_, ok := seen[o]` to ask. The empty struct takes up zero bytes, and in a set with millions of keys that saves memory. Everywhere else, `bool` reads better.

## make and the nil map

A map can also be created with `make`, which accepts an initial size as a hint to avoid reallocations:

```go
prices := make(map[string]float64, 100)
prices["coffee"] = 4.5
fmt.Println(prices)
```

The zero value of a map is `nil`. A `nil` map can be read (everything is zero) and looped over (there is nothing), but **writing** to it is a panic:

```go,should_panic
var registry map[string]int
fmt.Println(registry["Ana"], len(registry))
registry["Ana"] = 31
```

Unlike `append`, which creates the array when the slice is `nil`, a map has to exist before the first write. Create it with `make` or with an empty literal, `map[string]int{}`.

## Looping has no order

`for range` over a map gives you key and value, in an order that Go shuffles on purpose on every loop, so nobody depends on it:

```go
capitals := map[string]string{
	"Brazil": "Brasília", "Japan": "Tokyo", "Kenya": "Nairobi",
}
for country, city := range capitals {
	fmt.Println(country, city)
}
```

Run the example a few times: the order changes.

When order matters (to show on screen, for a test), take the keys, sort them and loop over the sorted list. The `maps` and `slices` packages do this in one line:

```go
capitals := map[string]string{
	"Brazil": "Brasília", "Japan": "Tokyo", "Kenya": "Nairobi",
}
for _, country := range slices.Sorted(maps.Keys(capitals)) {
	fmt.Println(country, capitals[country])
}
```

`maps.Keys` doesn't return a slice but an **iterator**: a function that hands over the keys one at a time, a form that came with Go 1.23 and that `for range` can also loop over. `slices.Sorted` consumes the iterator and returns a sorted slice. The chapter on iterators shows how to write one.

You can change the map during the loop, with two rules. **Deleting** is safe: a pair deleted before its turn doesn't show up anymore. **Creating** is allowed, but the new pair may or may not show up in the rest of the loop, and that changes from one run to the next. Don't write code that depends on the answer.

```go
stock := map[string]int{"coffee": 3, "bread": 0, "cake": 0}
for product, quantity := range stock {
	if quantity == 0 {
		delete(stock, product)
	}
}
fmt.Println(stock)
clear(stock)
fmt.Println(len(stock))
```

`clear` empties the map in one go, with no loop.

## Maps are references

A map is, inside, a pointer to a structure on the heap. Assigning a map to another variable or passing it to a function doesn't copy the pairs: both variables see the same map.

```go
func Reset(m map[string]int) {
	for k := range m {
		m[k] = 0
	}
}

points := map[string]int{"Ana": 10, "Bruno": 7}
alias := points
alias["Carla"] = 3
Reset(points)
fmt.Println(points)
```

For an independent copy, use `maps.Clone`, which creates another map and copies the pairs:

```figure map-shared
Two variables, one map. `maps.Clone` makes the second one.
```

The copy is only one level deep. If the values are slices or other maps, both maps go on sharing them.

## Which types can be keys

The key has to be of a type that is **comparable** with `==`: numbers, strings, `bool`, pointers, channels, arrays and structs made only of those types. An interface works too, but storing in it a value that can't be compared, like a slice, is a panic. Slices, maps and functions aren't comparable and can't be keys:

```go,compile_fail,erro:invalid map key type
visits := map[[]string]int{}
fmt.Println(visits)
```

A struct as the key solves the case of a composite key, without having to join strings:

```go
type Position struct{ Row, Column int }

board := map[Position]string{}
board[Position{0, 0}] = "X"
board[Position{1, 2}] = "O"
fmt.Println(board[Position{1, 2}], len(board))
```

## Maps of maps and of slices

A map's value can be anything, including another map or a slice. With nested maps, remember that the inner map also starts out `nil` and has to be created before the first write:

```go
classes := map[string][]string{}
classes["morning"] = append(classes["morning"], "Ana")
classes["morning"] = append(classes["morning"], "Bruno")
classes["afternoon"] = append(classes["afternoon"], "Carla")
fmt.Println(classes)

sales := map[string]map[string]int{}
if sales["Recife"] == nil {
	sales["Recife"] = map[string]int{}
}
sales["Recife"]["coffee"] += 3
fmt.Println(sales)
```

`append` on a `nil` slice works, so the map of slices needs no special care. The map of maps needs the `if`.

Structs need care of a different kind. Reading a field straight from the map works, but changing just that field doesn't compile:

```go,compile_fail,erro:cannot assign to struct field
type Product struct{ Price, Quantity int }

stock := map[string]Product{"coffee": {Price: 12, Quantity: 3}}
stock["coffee"].Quantity = 2
```

A map element can move when the map grows, as the last section shows, so Go doesn't let you change a piece of it. Take the struct out, change it and store it back: `p := stock["coffee"]`, `p.Quantity = 2`, `stock["coffee"] = p`.

## Maps and goroutines

A map can't be used by two goroutines at the same time when one of them writes. When the runtime notices, it ends the program with `concurrent map writes` or `concurrent map read and map write`, fatal errors that not even `recover` catches. But it doesn't always notice, and then the map can silently end up with wrong data. The chapter on mutexes shows how to protect a shared map.

## Inside a map

Looking for a name in a list of a million, one by one, takes about 0.3 milliseconds on a 2024 Mac. In a map of the same size, the same search takes 4 nanoseconds: seventy thousand times less. The map doesn't search faster. It **computes** where the key is.

The computation is called a *hash*: a function that turns the key into a well scattered 64-bit number. The same key always gives the same number, and similar keys give numbers that look nothing alike. That number says which piece of the table to look in, and the rest isn't even touched.

Since Go 1.24, the table is made of **groups** of 8 slots. The top 57 bits of the hash pick the group. The bottom 7 become a one-byte **tag**, stored next to each slot. To find a key, Go goes to the group, compares the tag with all eight at once, and only compares the whole key where the tag matches:

```figure map-lookup
Pick a key: the hash goes straight to the group, and the tag avoids almost every comparison.
```

A tag has 128 possible values, so two different keys share one once in 128 times; comparing the whole key settles it. If the group is full and the key isn't in it, the search moves on to another group. If there is an empty slot, it ends there: the key, if it existed, would be in that slot.

This only works with room to spare. The fuller the table, the more searches move from one group to the next, so it grows before it fills up:

```figure map-growth
Store pairs until the table grows, and follow one key as it moves.
```

The numbers are those of today's Go: up to 8 pairs fit in a single group, and the table doubles when it goes past 7/8 of its slots. The price of the fast search is free memory, and a big job every now and then. `make` with a size avoids the growing along the way. A table with 1024 slots no longer doubles: it splits in two, so that a huge map doesn't have to move everything in a single write.

Four rules of this chapter come from here:

- The key has to be **comparable**, because the search ends with an `==`.
- There is no `&m["coffee"]`, and you can't change a field inside the map: the next growth would take the element to another address.
- The order means nothing: it comes from the hash, which uses a random seed for each map, and the start of each loop is random too.
- A goroutine that writes may be moving everything, and another one reading at that instant would find the table half done.
