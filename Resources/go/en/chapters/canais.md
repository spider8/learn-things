## Goroutines

A **goroutine** is a function running at the same time as the rest of the program. Just write `go` before a call:

```go
func Count(name string) {
	for i := range 3 {
		fmt.Println(name, i)
	}
}

go Count("goroutine")
Count("main")
time.Sleep(10 * time.Millisecond)
```

Goroutines are cheap: they start with a stack of a few kilobytes, which grows when it needs to, and the Go runtime spreads them across the operating system's threads. A program with ten thousand goroutines is normal; with ten thousand threads, it isn't.

Two things to notice in the example. The order of the lines changes from one run to the next, because the two functions run at the same time and nothing decides which one moves first. And the `time.Sleep` at the end is only there because, when `main` ends, the program ends, with or without goroutines still running. Waiting with `Sleep` is a guess; the right way to wait is the subject of the rest of the chapter.

## Channels

A **channel** is a typed pipe through which goroutines exchange values. It is created with `make`, and the `<-` arrow shows the direction of the data: `c <- v` sends, `v := <-c` receives.

```go
func Double(n int, result chan int) {
	result <- n * 2
}

c := make(chan int)
go Double(21, c)
fmt.Println(<-c)
```

On a channel created like this, with no size, a send **waits** until someone receives, and a receive waits until someone sends. The two sides meet, and that is why this example doesn't need `Sleep`: `main` stays stopped at `<-c` until the goroutine sends the value.

`make` is required: the zero value of a channel is `nil`, and sending or receiving on a `nil` channel waits forever.

That waiting is also what Go uses to synchronize. One of the Go proverbs sums up the philosophy: don't communicate by sharing memory; share memory by communicating.

## Deadlock

If every goroutine is stopped waiting on a channel and nobody else can unblock them, the runtime notices and ends the program with a fatal error:

```go,should_panic
c := make(chan int)
c <- 1
fmt.Println(<-c)
```

`main` sends, and the send waits for someone to receive. But the one who would receive is `main` itself, on the next line, which it never reaches. The runtime reports `all goroutines are asleep - deadlock!`.

This detection only works when **all** of them are stopped. If one goroutine gets stuck on a channel while the rest of the program goes on, nobody tells you: it takes up memory until the program ends. This is called a goroutine leak.

## Buffered channels

A size in `make` creates a **buffered** channel: sends only wait when the buffer is full, and receives, when it is empty.

```go
queue := make(chan string, 2)
queue <- "first"
queue <- "second"
fmt.Println(len(queue), cap(queue))
fmt.Println(<-queue)
fmt.Println(<-queue)
```

The buffer is there to absorb bursts: the producer doesn't need to stop at every value while the consumer is busy. But it doesn't eliminate deadlocks, it only postpones them until the buffer fills up. In the example from the previous section, `make(chan int, 1)` would be enough for the program to finish: the single send fits in the buffer, and `main` reaches the receive. With a second send before the receive, the deadlock comes back. When in doubt, start without a buffer.

## Closing and ranging

The sender can **close** the channel with `close`, to signal that nothing more is coming. On the other side, a `for range` over a channel receives values until the channel is closed and drained:

```go
func Countdown(from int, c chan int) {
	for i := from; i > 0; i-- {
		c <- i
	}
	close(c)
}

c := make(chan int)
go Countdown(3, c)
for n := range c {
	fmt.Println(n)
}
fmt.Println("done")
```

After the channel is closed, you can still receive the values left in the buffer. Once it is empty, every receive returns the type's zero value and `ok == false`, without waiting. The form with `ok` tells you whether the value came from a real send. Before running it, predict both lines:

```go
c := make(chan int, 1)
c <- 7
close(c)
v, ok := <-c
fmt.Println(v, ok)
v, ok = <-c
fmt.Println(v, ok)
```

Sending on a closed channel is a panic, and so is closing it twice, and that is why the rule is: only the sender closes, and only when it has finished sending. The receiver never closes.

```go,should_panic
c := make(chan int, 1)
close(c)
c <- 1
```

## Direction in parameters

A parameter can declare that the function only sends (`chan<- int`) or only receives (`<-chan int`). The compiler rejects use in the wrong direction, and anyone reading the signature already knows each one's role:

```go,compile_fail,erro:cannot receive from send-only channel
func Produce(out chan<- int) {
	out <- 1
	fmt.Println(<-out)
}

c := make(chan int, 1)
Produce(c)
```

A plain `chan int` converts by itself to either direction in the call.

## select

`select` waits on several channels at once and goes ahead with the first one that becomes ready; if several are ready already, it picks one at random. With `time.After`, which returns a channel that receives a value after some time, it becomes a deadline:

```go
slow := make(chan string, 1)
go func() {
	time.Sleep(50 * time.Millisecond)
	slow <- "answer"
}()

select {
case r := <-slow:
	fmt.Println(r)
case <-time.After(10 * time.Millisecond):
	fmt.Println("gave up waiting")
}
```

The buffer of 1 in `slow` prevents a leak. After giving up, nobody reads the channel anymore: without the buffer, the goroutine would be stuck on the send forever; with it, the answer fits, and the goroutine ends.

A `default` in a `select` runs when no channel is ready, which lets you try to send or receive without getting stuck:

```go
c := make(chan int, 1)
for i := range 3 {
	select {
	case c <- i:
		fmt.Println("sent", i)
	default:
		fmt.Println("full, dropped", i)
	}
}
```

## Waiting for several goroutines

To wait for a group of goroutines to finish, the `sync` package has `WaitGroup`. The `Go` method starts a function in a goroutine and counts it; `Wait` waits for all of them:

```go
var wg sync.WaitGroup
results := make([]int, 5)
for i := range 5 {
	wg.Go(func() {
		results[i] = i * i
	})
}
wg.Wait()
fmt.Println(results)
```

Each goroutine writes to a different position in the slice, so there is no contention.

The `Go` method arrived in Go 1.25. In older code, the same is done with `wg.Add(1)` before each `go` and `defer wg.Done()` at the start of the goroutine.

Watch out for panics: in a goroutine, a panic brings down the whole program, and a `recover` in the function that started it doesn't catch it. Only a `defer` inside the goroutine itself would.

```go,should_panic
defer func() { fmt.Println("recover:", recover()) }()
go func() { panic("something broke") }()
time.Sleep(50 * time.Millisecond)
```

When several goroutines write to **the same** place, waiting isn't enough: that is the subject of the chapter on mutexes.

## A pattern: workers

Putting the pieces together: a queue of jobs in a channel, a few workers reading from it, and the results coming back through another channel. The `WaitGroup` says when they have all finished, so the results channel can be closed:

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

The results arrive in any order, but the sum is always the same. This is the shape of many servers and tools written in Go: the work splits itself among however many workers there are.

## Canceling with context

Whoever starts a piece of work sometimes needs to tell it to stop: the user closed the page, the time ran out. The `context` package carries that message. A `context.Context` is passed as the first parameter, and its `Done` method returns a channel that is closed when it is time to stop:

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

Always call the cancel function, with `defer`, even when everything works: it releases what the context was holding, like the timer for the deadline. And remember that a context only sends a message. A goroutine that never looks at `ctx.Done()` keeps running.
