## When two goroutines touch the same data

The previous chapter ended with goroutines each writing to their own place. Now the hard case: a hundred goroutines adding one to **the same** counter, a thousand times each.

```go
total := 0
var wg sync.WaitGroup
for range 100 {
	wg.Go(func() {
		for range 1000 {
			total++
		}
	})
}
wg.Wait()
fmt.Println(total)
```

The right answer would be 100000, and it almost never is. `total++` looks like a single operation, but it is three: read the value, add one, write it back. Two goroutines read 41 at the same time, both write 42, and an increment disappears. Run it a few times: the number changes on every run.

```figure lost-update
Choose who moves at each step. When both read 41, one increment disappears.
```

There are 20 ways to interleave the three steps of one with the three steps of the other, and in 18 of them an increment is lost. The only safe ones are the two where one finishes before the other starts. That is what a lock does: it doesn't make anything faster, it just forbids the other 18.

This is called a **data race**: two goroutines access the same variable at the same time, and at least one of them writes. And the damage can go beyond a wrong number. With a value that takes up more than one word of memory, like a slice, a string or an interface, a read can get half of the old value and half of the new one. The Go memory model warns that this can corrupt the program's memory, and treats every race as a bug.

## The race detector

Go comes with a detector: build or test with `-race`, and the program warns you when two goroutines cross paths on a variable without synchronization, showing both lines involved.

This is the program from the start of the chapter, now with the detector on. Run it and read the report: it gives the line of the current access and of the `Previous` one, which here are the same.

```go,corrida
total := 0
var wg sync.WaitGroup
for range 100 {
	wg.Go(func() {
		for range 1000 {
			total++
		}
	})
}
wg.Wait()
fmt.Println(total)
```

In tests, the report is the same:

```text
$ go test -race
==================
WARNING: DATA RACE
Read at 0x00c000012345 by goroutine 8:
  exercicio.Increment.func1()
      counter.go:12 +0x3c
Previous write at 0x00c000012345 by goroutine 7:
  ...
```

The detector only reports a race that happens in that run: a test that passes with `-race` doesn't prove the code has none. On the Mac it comes ready with Go; on Linux and Windows it also needs a C compiler.

In the Playground, make `// go run -race` the first line to turn the detector on for your program. In this app, the exercises in this chapter run with `-race`, and the tests set many goroutines fighting over the same data, to give the race a chance to happen.

## sync.Mutex

A **mutex** (from *mutual exclusion*) is a lock: only one goroutine at a time gets from `Lock` to `Unlock`. The others wait at the door.

```go
var (
	mu    sync.Mutex
	total int
	wg    sync.WaitGroup
)
for range 100 {
	wg.Go(func() {
		for range 1000 {
			mu.Lock()
			total++
			mu.Unlock()
		}
	})
}
wg.Wait()
fmt.Println(total)
```

Now it is 100000 every time. The stretch between `Lock` and `Unlock` is the **critical section**, and it should be short: while one goroutine is inside, every other goroutine that wants the same lock is stopped.

The lock itself is cheap; the line is what costs. Measured on an M4 Pro, a `Lock` and `Unlock` pair on a free lock took 2 nanoseconds, and with 12 goroutines competing for it, around 100 per turn. That is why you don't fetch anything from the network or the disk while holding a lock: ten milliseconds inside are ten milliseconds for everyone in line.

Besides letting one through at a time, the lock guarantees what the next one sees. The **happens before** rule from the previous chapter applies: everything a goroutine wrote before `Unlock` is visible to whoever does the next `Lock` on the same lock. Without the lock on both sides there is no such connection, and a read may return an old value even after the write has happened.

## The lock lives next to the data

The Go way to organize this is to put the mutex in the same struct as the data it protects, with lowercase fields, and to allow changes to that data only through methods:

```go
type Counter struct {
	mu     sync.Mutex
	values map[string]int
}

func NewCounter() *Counter {
	return &Counter{values: map[string]int{}}
}

func (c *Counter) Add(key string) {
	c.mu.Lock()
	defer c.mu.Unlock()
	c.values[key]++
}

func (c *Counter) Value(key string) int {
	c.mu.Lock()
	defer c.mu.Unlock()
	return c.values[key]
}

visits := NewCounter()
var wg sync.WaitGroup
for range 50 {
	wg.Go(func() { visits.Add("home") })
}
wg.Wait()
fmt.Println(visits.Value("home"))
```

The `defer c.mu.Unlock()` right after `Lock` guarantees the lock is released on any exit from the function, including a `return` in the middle or a panic. Forgetting an `Unlock` hangs the program forever on the next attempt. The same happens if a method that already holds the lock calls another one that locks the same mutex: the lock doesn't recognize who is holding it, and the goroutine waits for itself.

Notice too that the read in `Value` locks. Reading without the lock while another goroutine writes is also a race, for the reason in the previous section: whoever didn't go through the lock has no guarantee about what they see.

## Never copy a mutex

A copied mutex is a different lock, and the protection disappears without anyone noticing. That is why the methods of a struct with a mutex use a pointer receiver, and `go vet` warns you when someone forgets:

```go,aviso
type Scoreboard struct {
	mu     sync.Mutex
	points int
}

func (s Scoreboard) Value() int {
	s.mu.Lock()
	defer s.mu.Unlock()
	return s.points
}

var s Scoreboard
fmt.Println(s.Value())
```

The program compiles and runs, but each call to `Value` locks its own copy, and the read is left unprotected. With `func (s *Scoreboard) Value()`, the warning goes away.

## Readers and writers

When the data is read a lot and written rarely, `sync.RWMutex` lets several readers in together and only requires exclusive access from whoever writes. `RLock` and `RUnlock` to read; `Lock` and `Unlock` to write:

```go
type Cache struct {
	mu   sync.RWMutex
	data map[string]string
}

func (c *Cache) Get(key string) (string, bool) {
	c.mu.RLock()
	defer c.mu.RUnlock()
	v, ok := c.data[key]
	return v, ok
}

func (c *Cache) Set(key, value string) {
	c.mu.Lock()
	defer c.mu.Unlock()
	c.data[key] = value
}

c := &Cache{data: map[string]string{}}
c.Set("language", "en-US")
fmt.Println(c.Get("language"))
```

```figure mutex-queue
The longer the lock is held, the longer the line. With `RWMutex`, readers go in together.
```

A writer in line blocks the readers that arrive after it. Without that rule, a steady stream of reads would leave the write waiting forever. It comes with a trap: a goroutine that already holds an `RLock` can't ask for another. If a writer arrived between the two, the second request waits for the writer, which waits for the first one, and nobody moves.

When in doubt, start with a plain `Mutex`. `RWMutex` does more bookkeeping on every entry and only pays off when reads really dominate and take a while. A measurement tells you that better than intuition.

## Atomic counters

For a single number, the `sync/atomic` package has types whose operations are indivisible in the processor itself, with no lock:

```go
var total atomic.Int64
var wg sync.WaitGroup
for range 100 {
	wg.Go(func() {
		for range 1000 {
			total.Add(1)
		}
	})
}
wg.Wait()
fmt.Println(total.Load())
```

On a free counter, an `Add` cost the same 2 nanoseconds as the mutex; with 12 goroutines on the same counter, around 40, less than half. The cores still compete for the same memory, but nobody stops or has to be woken.

Atomics are for counters and isolated flags. When two variables need to change together (a balance and a history, for example), making each one atomic isn't enough: between the two operations, another goroutine can see the first one changed and the second not. That calls for a mutex.

## The check and the change under the same lock

An account has 100, and two withdrawals of 80 arrive. The code below locks on every access to the balance, so it has no data race at all. Even so, it can leave the account at -60:

```go
type Account struct {
	mu      sync.Mutex
	balance int
}

func (a *Account) Balance() int {
	a.mu.Lock()
	defer a.mu.Unlock()
	return a.balance
}

func (a *Account) Take(amount int) {
	a.mu.Lock()
	defer a.mu.Unlock()
	a.balance -= amount
}

account := &Account{balance: 100}
var wg sync.WaitGroup
for range 2 {
	wg.Go(func() {
		if account.Balance() >= 80 {
			time.Sleep(time.Millisecond) // look up the daily limit
			account.Take(80)
		}
	})
}
wg.Wait()
fmt.Println("balance", account.Balance())
```

The problem sits between the two locks. `Balance` returns 100 and lets go; by the time `Take` runs, that 100 may have changed. The `Sleep` only makes the gap last long enough for you to see the -60 on almost every run: without it, the bug is still there and shows up once in many.

```figure check-then-act
Each step is protected, and the balance still goes negative. The check and the withdrawal need the same lock.
```

This is called a **race condition**, and it isn't the same thing as a data race. A data race is an unprotected access, and `-race` finds it. A race condition is a result that depends on who gets there first, and `-race` stays quiet, because every access is correct. The bug is in the decision, made with a value that had expired.

The rule: the **decision and the change** that depends on it go in the same critical section. Instead of offering `Balance` and `Take` and leaving the math to the caller, the type offers a `Withdraw` that checks and takes in one go, and returns whether it worked.

## Two locks, always in the same order

A transfer touches two accounts, and needs both locks at once. If each transfer locks the source account first, two opposite transfers can trap each other:

```go,should_panic
var account1, account2 sync.Mutex
var wg sync.WaitGroup
wg.Go(func() {
	account1.Lock()
	time.Sleep(10 * time.Millisecond)
	account2.Lock()
})
wg.Go(func() {
	account2.Lock()
	time.Sleep(10 * time.Millisecond)
	account1.Lock()
})
wg.Wait()
```

The first one holds account 1 and waits for 2. The second one holds 2 and waits for 1. Neither is going to let go of what it has, and the waiting closes into a circle.

```figure lock-order
Each one holds what the other is waiting for. With a single order, the circle never closes.
```

Here the runtime reported the deadlock because there was no goroutine left to run. On a server, the rest of the program keeps going, and those two accounts stay stuck in silence.

The cure is a single order: whoever needs several locks always takes them in the same sequence, for example the account with the lowest number first. The one that arrives later waits at the first lock, holding nothing anyone else wants. If no order comes naturally, it is worth asking whether one lock for both accounts would do.

## Just once, with sync.Once

Sometimes the question isn't who goes in first, but how to do something only once: read the configuration, build a table, open a connection, the first time anyone needs it. An `if table == nil` has the same bug as the withdrawal, the decision apart from the change. The `sync` package has the solution ready:

```go
var table = sync.OnceValue(func() map[string]int {
	fmt.Println("building the table")
	return map[string]int{"XS": 1, "S": 2, "M": 3}
})

var wg sync.WaitGroup
for range 3 {
	wg.Go(func() { fmt.Println(table()["M"]) })
}
wg.Wait()
```

`building the table` shows up once, and all three get the same map. Whoever arrives while the function is running waits for it, and everything it wrote is visible to all of them. `sync.OnceValue` returns a function that keeps the result; the older `sync.Once` only runs something, with `once.Do(f)`.

## Channel or mutex?

The two tools solve different problems. A channel **passes** data from one goroutine to another, and the receiver becomes its only owner; it is the right choice for work queues, results and signals that something has finished. A mutex **protects** data that stays in one place and that several goroutines look at; it is the right choice for caches, counters and shared state.

If you catch yourself setting up a goroutine just to hold a map and answer requests over channels, a mutex will probably be simpler. If you are locking and unlocking to pass a value from one goroutine to another, a channel will probably be clearer.
