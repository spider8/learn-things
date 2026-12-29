## Goroutines

A program that fetches five pages one after the other spends almost all of its time stopped, waiting for the network. If it can wait for all five at once, it takes as long as the slowest one instead of the sum. In Go, you do that with a **goroutine**: a function that runs at the same time as the rest of the program. Just write `go` before the call:

```go
func Count(name string) {
	for i := range 3 {
		fmt.Println(name, i)
		time.Sleep(time.Millisecond)
	}
}

go Count("goroutine")
Count("main")
time.Sleep(10 * time.Millisecond)
```

Run it a few times: the order of the lines changes, because both functions are moving at the same time and nothing decides which one prints first. Now delete the `Sleep` inside the loop. `main` starts coming out whole, ahead of the other, in almost every run, because it finishes the loop in microseconds while the new goroutine is still waiting for its turn to run. The output looks the same every time, and the order still isn't guaranteed: counting on it is the mistake.

The `time.Sleep` at the end is there for another reason. When `main` ends, the program ends, with or without goroutines still running. Waiting with `Sleep` is a guess; the right way to wait is the subject of the rest of the chapter.

Two similar words describe different things. **Concurrency** is having several tasks under way, each at its own point; **parallelism** is having several move forward at the same instant. On a processor with one core only the first exists: the goroutines take turns. With several cores you get both, and the program is the same.

Goroutines are cheap. Each one starts with 2 KB of stack, which grows when it needs to, and creating one and waiting for it takes a few hundred nanoseconds. Measured on a Mac, a hundred thousand stopped goroutines took up 2.8 KB each, 280 MB in total. A program with ten thousand goroutines is normal; with ten thousand threads, it isn't.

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

If every goroutine is stopped waiting for another one, nobody is left to unblock them. The runtime notices and ends the program with a fatal error:

```go,should_panic
c := make(chan int)
c <- 1
fmt.Println(<-c)
```

`main` sends, and the send waits for someone to receive. But the one who would receive is `main` itself, on the next line, which it never reaches. The runtime reports `all goroutines are asleep - deadlock!`.

The runtime finds this out by counting: if no goroutine can run and nothing else is going to wake one up, it's over. A goroutine waiting for a timer or the network can still be woken, and that is why an idle server, waiting for connections, is never reported as a deadlock.

The same count explains the limit of the detection: it only works when **all** of them are stopped. If one goroutine gets stuck on a channel while the rest of the program goes on, nobody tells you, and it takes up memory until the program ends. This is called a goroutine **leak**, and the section on `select` shows the most common case.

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

In the figure, start with capacity 0 and send: the sender stops with the value in hand. Then compare with 2, and finish by leaving `main` alone on both sides.

```figure channel-buffer
Send and receive with a capacity from 0 to 3 and see who waits.
```

Inside, a channel is a circular queue of fixed size, with one lock protecting everything and two lines of stopped goroutines: those that want to send and those that want to receive. A send first checks whether someone is waiting for a value, and if so hands it over directly. With nobody waiting, it uses a free slot; with no free slot, it joins the line and stops.

Stopping and waking goroutines is the expensive part. Measured on an M4 Pro, passing a value without a buffer cost around 100 nanoseconds, and with a buffer of 128, around 30, because most sends find a free slot. Both are small: the difference only matters when the work done with each value takes less than that.

The buffer is there to absorb bursts: the producer doesn't need to stop at every value while the consumer is busy. But it doesn't eliminate deadlocks, it only postpones them until the buffer fills up. In the example from the previous section, `make(chan int, 1)` would be enough for the program to finish; with a second send before the receive, the deadlock comes back. And if the producer is always faster, any buffer fills up. When in doubt, start without one.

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

```figure channel-close
Closing doesn't discard what's in the channel; it just says nothing else is coming.
```

The rules fit in a table, and it settles most doubts about channels:

| | `nil` | open | closed |
|---|---|---|---|
| send | waits forever | sends, or waits for a slot | panic |
| receive | waits forever | receives, or waits for a value | what was left; then zero and `false` |
| `close` | panic | closes | panic |

Closing is optional. A channel left open doesn't hold on to any resource, and the garbage collector picks it up like any other value. Close it when someone on the other side needs to know it's over, as `for range` does.

Closing also works as a signal to many at once. A send wakes **one** goroutine; `close` wakes **all** of those waiting on the channel. Since there is no data to send, the channel is usually of `struct{}`, a type that takes up no bytes at all:

```go
start := make(chan struct{})
var wg sync.WaitGroup
for i := range 3 {
	wg.Go(func() {
		<-start
		fmt.Println("runner", i, "left")
	})
}
fmt.Println("everyone ready")
close(start)
wg.Wait()
```

The line `everyone ready` always comes out first, and the other three, in any order. The `WaitGroup`, which holds `main` until the three finish, comes up three sections from now.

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

A plain `chan int` converts by itself to either direction in the call. There is no way back: a function that was given only the sending end can't read. The compiler also rejects `close` on a receive-only channel, so the rule that the receiver never closes no longer depends on anyone's memory.

## select

`select` waits on several channels at once and goes ahead with the first one that becomes ready. If several are ready already, it picks one **at random**. That is on purpose: if the order of the cases counted, a channel at the top that is always full would leave the ones below without a turn.

```figure select-ready
Turn channels on and run the `select`: one of the ready ones wins, at random.
```

With `time.After`, which returns a channel that receives a value after some time, `select` becomes a deadline:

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

```figure goroutine-leak
Nobody reads the channel anymore: without the buffer, the goroutine is stuck forever.
```

On a server, this shows up as memory that only goes up. The number of goroutines alive, which `runtime.NumGoroutine()` returns, is the first place to look, and since Go 1.27 the profiling package has a report just for stuck goroutines, `goroutineleak`.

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

The `nil` channel, which so far was only a trap, has a use in `select`: since it is never ready, its case is **switched off**. That is how you read two channels until both are closed. A closed channel is always ready, and without `a = nil` the loop would keep receiving zeros from it:

```go
a, b := make(chan int), make(chan int)
go func() { a <- 1; a <- 2; close(a) }()
go func() { b <- 10; close(b) }()

sum := 0
for a != nil || b != nil {
	select {
	case v, ok := <-a:
		if !ok {
			a = nil
			continue
		}
		sum += v
	case v, ok := <-b:
		if !ok {
			b = nil
			continue
		}
		sum += v
	}
}
fmt.Println(sum)
```

## Waiting for several goroutines

To wait for a group of goroutines to finish, the `sync` package has `WaitGroup`. It is a counter: the `Go` method adds 1 and starts a function in a goroutine, each one that finishes subtracts 1, and `Wait` waits for zero.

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

The `Go` method arrived in Go 1.25. In older code, the same is done with `wg.Add(1)` before each `go` and `defer wg.Done()` at the start of the goroutine. Where `Add` goes matters: inside the goroutine, it may run after `Wait`, which then finds the counter at zero and waits for nobody.

```figure waitgroup-counter
`Wait` only passes when the counter reaches zero. See why `Add` comes before `go`.
```

Watch out for panics: in a goroutine, a panic brings down the whole program, and a `recover` in the function that started it doesn't catch it. Only a `defer` inside the goroutine itself would.

```go,should_panic
defer func() { fmt.Println("recover:", recover()) }()
go func() { panic("something broke") }()
time.Sleep(50 * time.Millisecond)
```

When several goroutines write to **the same** place, waiting isn't enough: that is the subject of the chapter on mutexes.

## What a channel guarantees

In the `WaitGroup` example, `main` reads `results` with no lock at all. Why can it trust what it reads? It's a fair question: each core has its own cache, and the compiler is allowed to reorder writes. Without a rule, one goroutine could see what another wrote out of order, or not see it at all.

The rule is called **happens before**, and it is part of Go's memory model. Everything a goroutine did before a send is visible to whoever received that value. The same holds for three other meeting points:

| what a goroutine did before… | is visible to whoever… |
|---|---|
| sending a value | received that value |
| closing the channel | found out it was closed |
| finishing, inside `wg.Go`, or calling `Done` | got past `Wait` |
| releasing a lock | took the same lock afterwards |

So a channel delivers two things: the value, and certainty about everything that came before it. In the example below, the sentence doesn't go through the channel, and `main` still reads it safely:

```go
var sentence string
ready := make(chan struct{})
go func() {
	sentence = "hello"
	close(ready)
}()
<-ready
fmt.Println(sentence)
```

Time isn't in the table. Sleeping for 100 milliseconds looks like more than enough for the goroutine to write, and it almost always is, but nothing connects the write in one to the read in the other. That is a **data race**, and Go's detector reports it even when the output comes out right:

```go,corrida
x := 0
go func() { x = 1 }()
time.Sleep(100 * time.Millisecond)
fmt.Println(x)
```

The next chapter shows what a race breaks and how to use that detector.

## How goroutines run

The operating system only knows about threads, and each one takes up far more than 2 KB. Go puts goroutines on top of them using three pieces. The **goroutine** keeps the stack and the point where it stopped. The **thread** is what executes. Between the two there is a **slot**, called P in Go's source: to run Go code, a thread has to hold a slot, and each slot has its own queue of goroutines that are ready.

The number of slots is `GOMAXPROCS`, usually one per core. It decides how many goroutines run at the same instant; the others wait in a queue or are stopped.

```figure goroutine-scheduler
Many goroutines, few slots: one waiting on a channel gives up its slot for another.
```

Three rules make this work well. A goroutine waiting on a channel, a lock or `Wait` leaves the slot **without taking the thread along**, and the next in the queue moves in; the switch doesn't go through the operating system. A slot with no work takes half of another slot's queue. And a goroutine that computes without stopping is interrupted after about 10 milliseconds, so the others can move.

Waiting for the network works the same way: the goroutine stops, and the runtime wakes it when the data arrives. Reading a file from disk, on the other hand, may hold the thread, and in that case the slot goes to another thread. That is why server code in Go reads and writes as if it really waited, with no special functions, and still handles thousands of connections with a few threads.

This explains the order in the first section. A newly created goroutine joins the queue of `main`'s slot, and `main` keeps going. The last one launched goes ahead of the others, and with `GOMAXPROCS=1` five goroutines that print their own number usually come out as `4 0 1 2 3`. That is a detail of today's Go, and it may change in the next version: the only order you can count on is the one a channel, a lock or a `Wait` guarantees.
