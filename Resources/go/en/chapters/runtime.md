## A program inside yours

Compile a `Hello, World` and the file comes out at over 2 MB. Your code takes up almost none of that. The rest is the part of the standard library you used and the **runtime**: Go code that goes inside every executable and works while your program runs.

It isn't a virtual machine. Your code has already become processor instructions, and nothing interprets it. The runtime takes care of what the language promises and the hardware doesn't provide: it spreads goroutines over the cores (the chapter on channels showed how), makes stacks grow, hands out heap memory and finds out when that memory can be reused.

None of this asks anything of you. This guide is for when the program uses more memory than it should, or spends too long collecting garbage, and you need to know where to look.

## The stack that grows

Each goroutine has its own stack. In C, a thread's stack is usually reserved whole when the thread is created, with 1 to 8 MB. If Go did the same, a hundred thousand goroutines would ask for hundreds of gigabytes of addresses. It starts with **2 KB** and grows as needed.

The mechanism is simple. At the start of almost every function there is a check: is there room for one more frame? If not, the runtime reserves a stack of **twice** the size, copies the old one there, fixes the pointers that pointed inside it and carries on from where it stopped. Copying is expensive once, but since the size doubles, ten copies are enough to go from 2 KB to 2 MB.

That is why a deep recursion, which brings programs down in other languages, works:

```go
func Deep(n int) int {
	if n == 0 {
		return 0
	}
	return 1 + Deep(n-1)
}

fmt.Println(Deep(1_000_000))
```

There is a limit: 1 GB per goroutine, on a 64-bit system. A recursion that never stops gets there in a second or two, and the program dies with `fatal error: stack overflow`, which not even `recover` can catch. If you see that message, the case that ends the recursion is missing.

## Where heap memory comes from

The chapter on pointers showed when a variable goes to the heap. What happens there is still missing. Asking the operating system for memory at every `&Point{}` would be slow. The runtime asks for big chunks and divides them into slots of fixed sizes: 8 bytes, 16, 24, 32, 48, 64, and so on, about seventy sizes up to 32 KB. An object goes to the smallest slot it fits in.

What is left over is lost. An array of 33 bytes takes up a slot of 48, as you can measure:

```go
package main

import (
	"fmt"
	"runtime"
)

var outside *[33]byte

func main() {
	var before, after runtime.MemStats
	runtime.ReadMemStats(&before)
	for range 1000 {
		outside = new([33]byte)
	}
	runtime.ReadMemStats(&after)
	fmt.Println((after.TotalAlloc-before.TotalAlloc)/1000, "bytes each")
}
```

Each core has its own stock of free slots, so two goroutines allocate at the same time without fighting over a lock. Taking a slot takes a few nanoseconds. The cost that matters comes later: someone has to find out that it is vacant again.

## Finding the garbage

There is no `free` in Go. What finds out which memory is no longer needed is the **garbage collector**, and it has no way to know whether you *will* use an object. It asks something else: can the program still **get to** it? If no path of pointers leads to an object, no line of code can use it anymore.

The collector starts from the **roots**, what the program reaches directly: the variables on the stacks and the package variables. From there it follows the pointers, object by object, and marks what it finds. Three colors say how far along each one is: white for the ones not reached, gray for the ones reached but with pointers still to follow, and black for the ones already done. When there are no grays left, the whites are garbage:

```figure gc-mark-sweep
The collector follows arrows from the roots. What it can't reach is garbage.
```

Cut an arrow and run it again. Notice the pair `H` and `I`: they point to each other in a circle, and they are garbage all the same. A language that only counted how many pointers lead to each object would never let them go, because neither count gets to zero.

The second phase is the **sweep**: the slots that weren't marked go back to the stock. Live objects don't move, so the address of a variable on the heap never changes. The price is that free slots end up scattered among the taken ones, and that is what the fixed sizes are for: any vacant slot will do for the next object of the same size.

Almost all of this happens **while your program runs**, on about a quarter of the cores. The program could change a pointer in the middle of the marking and hide an object from the collector; to prevent that, during marking each pointer write also notifies the collector. The program only really stops at two moments, at the beginning and at the end. On an M4 Pro, with 68 MB live in three million objects, each pause took less than 0.05 milliseconds.

Since Go 1.26, the default collector uses a method called *Green Tea*. The colors and the roots are the same. What changes is the order: instead of jumping from object to object across memory, it gathers the ones that live close together and goes through them in one pass, which makes better use of the processor's cache.

## When to collect

A collection costs what is **live**, because that is what gets walked through. What is dead costs almost nothing. The only knob that matters comes from this: if the collector runs less often, each round costs the same and picks up more. The price is the garbage that builds up in between.

`GOGC` picks the point between the two. It says how much the heap may grow before the next collection, as a percentage of what the collector has to walk through, and it is 100 if you say nothing:

```
target = live + (live + roots) × GOGC / 100
```

With 8 MB live, 1 MB of stacks and 1 MB of global variables, the target is 8 + (8 + 2) × 100% = **18 MB**. The program allocates 10 MB, the collection runs, the heap goes back to 8, and it all starts again. With `GOGC=200`, the target goes up to 28 MB, and there are half as many collections.

```figure gc-pacing
More memory, fewer collections. `GOGC` picks the point.
```

The weak point shows up when the live part suddenly grows. A program with 600 MB live goes up to 1.2 GB, and in a 1 GB container the system kills it. `GOMEMLIMIT`, since Go 1.19, puts a ceiling on all of the runtime's memory: close to it, the collector runs earlier than `GOGC` would have it.

The ceiling is a goal, not a guarantee. If almost everything under it is live, there is nothing to pick up, and collecting nonstop would only stall the program. The runtime limits the collector to about half of the CPU and lets memory go over. A limit slightly below the container's memory is a good use; a limit that is too tight hides a program that needs more memory.

Both are environment variables, with nothing to recompile: `GOGC=200 GOMEMLIMIT=900MiB ./server`.

## What still leaks

The collector frees what can't be reached. What you can still reach but no longer use stays forever. These are the three cases behind almost every leak in Go:

- **A collection that only grows.** A package map that keeps one answer per user and never deletes any. It is a root, and everything in it is live.
- **A stuck goroutine.** It waits on a channel nobody closes, and its stack is a root too: everything its variables point to stays with it.
- **A piece that holds the whole.** A slice points to the whole array, not just to the part it shows. The same goes for a piece of a string.

The third is the most surprising one. Here, keeping 16 bytes of each file keeps the whole files in memory:

```go
package main

import (
	"fmt"
	"runtime"
	"slices"
)

func live() uint64 {
	runtime.GC()
	var m runtime.MemStats
	runtime.ReadMemStats(&m)
	return m.HeapAlloc >> 20
}

func main() {
	var kept [][]byte
	for range 100 {
		file := make([]byte, 1<<20)
		kept = append(kept, file[:16])
	}
	fmt.Println(live() >= 100)

	for i, k := range kept {
		kept[i] = slices.Clone(k)
	}
	fmt.Println(live() < 10)
	runtime.KeepAlive(kept)
}
```

The first `true` says that more than 100 MB are live because of 1,600 bytes. After `slices.Clone`, each piece has its own array, and the files go away. For strings, there is `strings.Clone`.

## Measure before you touch anything

Memory you don't allocate doesn't have to be collected. Before touching `GOGC`, check whether the program allocates for nothing, and measure instead of guessing. `testing.AllocsPerRun` counts the allocations of a function, and it works even outside a test:

```go
package main

import (
	"fmt"
	"strings"
	"testing"
)

var parts = strings.Fields(strings.Repeat("go ", 200))
var out string

func main() {
	adding := testing.AllocsPerRun(100, func() {
		text := ""
		for _, p := range parts {
			text += p
		}
		out = text
	})
	building := testing.AllocsPerRun(100, func() {
		var b strings.Builder
		b.Grow(400)
		for _, p := range parts {
			b.WriteString(p)
		}
		out = b.String()
	})
	fmt.Println(adding, building)
}
```

Adding strings creates a new one on every round, and the previous one becomes garbage. The `Builder` with its size reserved allocates once. The same two ideas settle most cases: reserving the size when you know it, with `make([]T, 0, n)` or `Grow`, and reusing a work area instead of creating another one on every round of the loop.

To see the collector at work in a program of yours, run it with `GODEBUG=gctrace=1`. One line comes out per collection:

```
gc 22 @0.035s 5%: 0.013+0.92+0.017 ms clock, …, 10->12->6 MB, 12 MB goal, …
```

It is the 22nd collection, at 35 milliseconds, and up to that point the collector has spent 5% of the CPU. The heap was at 10 MB when it started and at 12 when it finished, and 6 were live. The target was 12 MB, which is the calculation from the previous section. If the percentage is low, the collector isn't your problem, and the time is going somewhere else.

```cola
GOGC=200              fewer collections, more memory
GOGC=off              collect only near GOMEMLIMIT
GOMEMLIMIT=900MiB     a ceiling for the runtime's memory
GODEBUG=gctrace=1     one line per collection
runtime.GC()          a collection now (tests, measurements)
runtime.ReadMemStats  what is allocated, and how much so far
go test -benchmem     bytes and allocations per operation
testing.AllocsPerRun  allocations of a function
go build -gcflags=-m  what goes to the heap, and why
slices.Clone          lets go of a piece's big array
strings.Clone         the same, for a string
```
