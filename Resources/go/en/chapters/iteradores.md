## Handing over one value at a time

You want to go through the prime numbers up to a million, or the lines of a huge file, and maybe stop halfway. A function that returns a slice has to build the **whole** list before your loop sees the first element. If you stop at the third one, the rest of the work was thrown away.

The opposite way is for the function to hand over the values one by one, while the loop consumes them. Something that does this is called an **iterator**. You have already used one: `maps.Keys` doesn't return a slice of keys but an iterator, and `slices.Sorted` goes through it.

Since Go 1.23, `for range` accepts an iterator written by you. It is just a function, with an agreed shape.

## The function that receives yield

The shape is this: a function that receives another function, called `yield` by convention, and calls it once for each value.

```go
func Count(n int) iter.Seq[int] {
	return func(yield func(int) bool) {
		for i := range n {
			if !yield(i) {
				return
			}
		}
	}
}

for v := range Count(3) {
	fmt.Println(v)
}
```

There are two functions, one inside the other. The outer one, `Count`, receives the parameters and returns the inner one. The inner one is the iterator. The type `iter.Seq[int]` is just a name for `func(yield func(int) bool)`: an iterator of `int` values.

The secret is in who `yield` is. The compiler turns the **body of your loop** into a function and passes it to the iterator. Each `yield(i)` runs the body once, with `v` equal to `i`, and only returns when it is done. The two take turns, and never run at the same time:

```figure iterator-yield
The loop and the iterator take turns: each `yield` is one iteration.
```

There is no goroutine or channel in this story. They are ordinary function calls, and the compiler usually merges everything into a single loop. Adding up a hundred million numbers with `range Count(n)` or with `range n` takes the same time on an M4 Pro: 0.25 nanoseconds per iteration.

## What the bool means

`yield` returns `true` when the loop wants the next value, and `false` when it ended early, because of a `break` or a `return`. On `false`, the iterator has to stop and return.

If it opened something, like a file, close it in a `defer` inside the function that receives `yield`. The `defer` runs when the sequence ends, when the loop leaves early, and also when the loop body panics, in which case `yield` never gets to return.

If it ignores the answer and calls `yield` again, the program panics:

```go,should_panic
func Stubborn(n int) iter.Seq[int] {
	return func(yield func(int) bool) {
		for i := range n {
			yield(i)
		}
	}
}

for v := range Stubborn(5) {
	if v == 2 {
		break
	}
	fmt.Println(v)
}
```

The mistake is treacherous, because without the `break` everything works. Always write `if !yield(v) { return }`. If the iterator calls another function that also hands over values, the answer has to travel up through it to where it all started.

## Two values per iteration

For loops with two variables there is `iter.Seq2`, whose `yield` receives two values. They can be whatever makes sense: index and element, key and value, result and error.

```go
func Pairs[T any](list []T) iter.Seq2[T, T] {
	return func(yield func(T, T) bool) {
		for i := 0; i+1 < len(list); i += 2 {
			if !yield(list[i], list[i+1]) {
				return
			}
		}
	}
}

for name, city := range Pairs([]string{"Ana", "Recife", "Bia", "Olinda"}) {
	fmt.Println(name, "lives in", city)
}
```

The pair of result and error is for things that can fail halfway, like reading a file: `for line, err := range Lines(file)`. The loop checks `err` on every iteration, and the iterator stops after handing over the first one.

## What comes ready-made

The standard library speaks this language on both sides. On one side, functions that **return** iterators: `slices.Values(s)` and `slices.All(s)`, `maps.Keys(m)` and `maps.Values(m)`, and, since Go 1.24, `strings.SplitSeq` and `strings.Lines`, which cut up a string without building the list of pieces. On the other, functions that **consume** them: `slices.Collect` gathers everything into a slice, and `slices.Sorted` does the same in order.

```go
for part := range strings.SplitSeq("name=Ana;city=Recife", ";") {
	key, value, _ := strings.Cut(part, "=")
	fmt.Println(key, value)
}

prices := map[string]int{"bread": 2, "coffee": 9, "cake": 7}
fmt.Println(slices.Sorted(maps.Keys(prices)))
fmt.Println(slices.Collect(maps.Values(map[string]int{"only": 1})))
```

Since what goes in between is always `iter.Seq`, you can fit a function of your own between the two. A filter receives an iterator and returns another:

```go
func Filter[T any](seq iter.Seq[T], keep func(T) bool) iter.Seq[T] {
	return func(yield func(T) bool) {
		for v := range seq {
			if keep(v) && !yield(v) {
				return
			}
		}
	}
}

short := Filter(slices.Values([]string{"go", "rust", "c", "zig"}), func(s string) bool { return len(s) <= 2 })
fmt.Println(slices.Collect(short))
```

Nothing happens on the line that creates `short`. The filter only runs when someone goes through the result, and only as far as they go.

## What you gain, and what you lose

The main gain is memory. Building a slice of ten million numbers with `append` asked for 469 MB along the way and took 24 milliseconds; going through the same numbers with the iterator allocated nothing and took 2.5. The second gain is being able to stop: a sequence can be huge, or have no end at all, and the loop only pays for what it uses.

```go
func Doubles(n int) iter.Seq[int] {
	return func(yield func(int) bool) {
		for {
			if !yield(n) {
				return
			}
			n *= 2
		}
	}
}

for v := range Doubles(1) {
	if v > 1000 {
		fmt.Println("the first one above a thousand is", v)
		break
	}
}
```

What you lose is what the slice gave you for free: knowing the size, going back, taking the tenth element. Going through an iterator twice does the work twice, and some, like one that reads from the network, only work once. Notice `Doubles` too: it changes its own parameter, so a second loop over the **same** iterator would carry on from where the first one stopped. Keep the state in variables inside the function that receives `yield`, unless that is what you want.

If the values are already in a slice, return the slice. An iterator pays off when building the list would be expensive, when the caller may stop halfway, or when you want to hide how your collection stores things.

One last tool: `for range` goes through **one** iterator at a time. To walk along two at once, comparing one with the other, `iter.Pull` swaps the roles and returns a function you call to ask for the next value. It costs more, 37 nanoseconds per value on the same machine, and comes with a `stop` that you should call with `defer`.

```go
next, stop := iter.Pull(slices.Values([]string{"a", "b"}))
defer stop()
fmt.Println(next())
fmt.Println(next())
fmt.Println(next())
```
