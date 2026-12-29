## A queue and a few workers

A folder has ten thousand photos to shrink. One at a time uses a single core. Ten thousand goroutines at once don't work either: they compete for the same cores, and each one opens a photo in memory. The middle ground is a fixed number of **workers**, goroutines that take jobs from a queue until it runs out.

The pieces come from the previous chapters: a channel of jobs, another of results, and a `WaitGroup` that says when everyone has finished, so the results channel can be closed:

```go
func Worker(jobs <-chan int, results chan<- int) {
	for n := range jobs {
		results <- n * n
	}
}

jobs := make(chan int)
results := make(chan int)
var wg sync.WaitGroup
for range 3 {
	wg.Go(func() { Worker(jobs, results) })
}
go func() {
	for n := range 10 {
		jobs <- n
	}
	close(jobs)
}()
go func() {
	wg.Wait()
	close(results)
}()

sum := 0
for r := range results {
	sum += r
}
fmt.Println(sum)
```

Each `close` has a reason. Closing `jobs` ends the `for range` in each worker. Closing `results` ends the loop in `main`, and it can only happen after **all** of them have stopped sending; that is why a separate goroutine does it, after `Wait`. The results arrive in any order, but the sum is always the same.

Nobody decides in advance who does what. Whoever finishes a job receives the next one from the channel, and the work balances itself even when the jobs have different sizes:

```figure worker-pool
The same tasks with 1 to 4 workers, and the time until the last one ends.
```

The total time has two limits that no extra worker can beat: the sum divided by the number of workers, and the longest job. If the work is **computing**, more workers than cores doesn't help, and `runtime.NumCPU()` is a good start. If it is **waiting**, as with the network, the right number depends on how much the other side can take, and only measuring will tell.

## A limit without workers

Sometimes a queue of workers is more than you need. You just want to start one goroutine per job without letting more than three run together, because the server on the other side can't take it. A buffered channel plays that part: it becomes a **semaphore**, where each slot is a permit.

```go
limit := make(chan struct{}, 3)
var wg sync.WaitGroup
var running, peak atomic.Int64
for range 12 {
	wg.Go(func() {
		limit <- struct{}{}        // take a permit, or wait
		defer func() { <-limit }() // give it back on the way out

		n := running.Add(1)
		for p := peak.Load(); n > p && !peak.CompareAndSwap(p, n); p = peak.Load() {
		}
		time.Sleep(5 * time.Millisecond)
		running.Add(-1)
	})
}
wg.Wait()
fmt.Println("at most", peak.Load(), "at the same time")
```

The fourth send finds the channel full and waits, until one of the first three takes its value out. The value doesn't matter, which is why the channel is of `struct{}`. The `defer` guarantees the permit is returned on any exit: a lost permit would lower the limit forever.

All twelve goroutines exist from the start; only three are working. That is fine for hundreds of jobs. For millions, prefer workers, which don't create a goroutine per job and keep the input from being read faster than the work gets done.

## Stages connected by channels

When the work has phases, each phase can be a function that takes a channel and returns another. Connected to each other, they form a *pipeline*: while the last stage handles the first value, the first stage is already producing the third.

```go
func Generate(upTo int) <-chan int {
	out := make(chan int)
	go func() {
		defer close(out)
		for n := 1; n <= upTo; n++ {
			out <- n
		}
	}()
	return out
}

func Square(in <-chan int) <-chan int {
	out := make(chan int)
	go func() {
		defer close(out)
		for n := range in {
			out <- n * n
		}
	}()
	return out
}

for s := range Square(Generate(4)) {
	fmt.Println(s)
}
```

The rule that makes this work: **each stage closes its own output**, when its input ends. The end travels by itself, from one end of the line to the other. The order is kept too, because there is one goroutine per stage.

The weak point shows up when the reader gives up. If the final loop leaves with a `break` after the first value, `Square` gets stuck trying to send the second, and `Generate`, the third: two leaked goroutines. What's missing is a way to tell the stages behind that nobody wants anything anymore, and that is the subject of the next sections.

## Canceling with context

Whoever starts a piece of work sometimes needs to tell it to stop: the user closed the page, the time ran out. In Go, no goroutine can kill another. It can only **tell** it, and the other one stops when it looks. The `context` package standardizes this. A `context.Context` is passed as the first parameter, and its `Done` method returns a channel that is closed when it is time to stop:

```go
func Fetch(ctx context.Context, delay time.Duration) (string, error) {
	select {
	case <-time.After(delay):
		return "answer", nil
	case <-ctx.Done():
		return "", ctx.Err()
	}
}

ctx, cancel := context.WithTimeout(context.Background(), 100*time.Millisecond)
defer cancel()
fmt.Println(Fetch(ctx, time.Millisecond))
fmt.Println(Fetch(ctx, time.Second))
```

`context.Background()` is the starting point, a context that is never canceled. `WithTimeout` creates a context with a deadline from it, and `ctx.Err()` says why it stopped: `context.DeadlineExceeded` when the time ran out, `context.Canceled` when someone called the `cancel` function. To cancel only by hand, with no deadline, there is `context.WithCancel`.

The signal is a channel being closed, so it reaches everyone who is waiting at once. It is also what the pipeline was missing: each send becomes a `select` between `out <- n` and `<-ctx.Done()`, and one cancellation releases every stage. A loop that only computes has no channel to wait on, and looks at `ctx.Err()` from time to time:

```go
func Count(ctx context.Context) int {
	n := 0
	for ctx.Err() == nil {
		n++
	}
	return n
}

ctx, cancel := context.WithTimeout(context.Background(), 5*time.Millisecond)
defer cancel()
fmt.Println(Count(ctx) > 0, ctx.Err())
```

Always call the cancel function, with `defer`, even when everything works: it releases what the context was holding, like the timer for the deadline. The compiler helps, because an unused `cancel` variable doesn't compile, and `go vet` warns you when some path leaves without calling it.

## A context cancels the ones below it

A request to a server opens several tasks, and some of those open others. Each `With…` creates a **child** of the context it was given, and together they form a tree. There is only one rule: canceling a context cancels all of its descendants, and never the ones above or beside it.

```figure context-tree
Cancel a context: it and everything below it stop, never the ones above.
```

Deadlines follow the same rule. A child can ask for less time than its parent, and never gets more: if the parent has 50 milliseconds and the child asks for an hour, both stop at 50 milliseconds.

```go
parent, cancelParent := context.WithTimeout(context.Background(), 50*time.Millisecond)
defer cancelParent()
child, cancelChild := context.WithTimeout(parent, time.Hour)
defer cancelChild()

start := time.Now()
<-child.Done()
fmt.Println(child.Err(), time.Since(start) < time.Second)
```

`ctx.Err()` only tells cancellation from a deadline. When you want to know **why**, `context.WithCancelCause` takes an error, and `context.Cause` returns it in any descendant:

```go
ctx, cancel := context.WithCancelCause(context.Background())
cancel(errors.New("the user closed the tab"))
fmt.Println(ctx.Err())
fmt.Println(context.Cause(ctx))
```

## Using a context without breaking it

The package is small, and its conventions matter more than its functions. All Go code follows them, and yours will fit in better if it does too.

- The context is the **first parameter**, and it is called `ctx`. Anyone reading the signature knows that the function can be interrupted.
- It isn't stored in a struct. A context belongs to one request, and a struct usually lives longer than that; once stored, it would cancel requests it has nothing to do with.
- Pass on the one you were given, not a new `context.Background()`, which would cut the tree at that point. If you don't know which one to use yet, `context.TODO()` puts that in writing.
- `context.WithValue` carries data that travels through the program along with the request, like a tracing number. It isn't for ordinary parameters: a value in there doesn't appear in the signature, and you only find out it's missing by running the program.

And remember that a context only sends a message. A goroutine that never looks at `ctx.Done()` or `ctx.Err()` keeps running, canceled or not.

## Stopping at the first error

What's left is to put the pieces together for the most common case: several tasks at once, where one failure makes the others useless. The first error is kept and cancels the context; the others see the signal and stop.

```go
func Download(ctx context.Context, page int) error {
	if page == 2 {
		return fmt.Errorf("page %d: not found", page)
	}
	select {
	case <-time.After(5 * time.Second):
		return nil
	case <-ctx.Done():
		return ctx.Err()
	}
}

ctx, cancel := context.WithCancel(context.Background())
defer cancel()
var wg sync.WaitGroup
var once sync.Once
var first error
for page := range 4 {
	wg.Go(func() {
		if err := Download(ctx, page); err != nil {
			once.Do(func() {
				first = err
				cancel()
			})
		}
	})
}
wg.Wait()
fmt.Println(first)
```

`main` returns right away, not in five seconds. `Once` settles two things: it keeps only the first error, and it makes sure the `context canceled` from the others, which are a consequence of it, don't cover it up. Reading `first` after `Wait` is safe, by the happens before rule.

This pattern is so common that it exists ready-made outside the standard library, in the `golang.org/x/sync/errgroup` package. It has the same `Go` and a `Wait` that returns the first error, with a `SetLimit` that plays the part of the semaphore.
