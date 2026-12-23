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

In the Playground, make `// go run -race` the first line to turn the detector on for your program. In this app, the exercises in this chapter run with `-race`. It only reports a race that happens in that run, so the tests set many goroutines fighting over the same data.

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

Notice too that the read in `Value` locks. Reading without the lock while another goroutine writes is also a race.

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

When in doubt, start with a plain `Mutex`. `RWMutex` only pays off when reads really dominate, and a measurement tells you that better than intuition.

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

Atomics are for counters and isolated flags. When two variables need to change together (a balance and a history, for example), making each one atomic isn't enough: between the two operations, another goroutine can see the first one changed and the second not. That calls for a mutex.

## Channel or mutex?

The two tools solve different problems. A channel **passes** data from one goroutine to another, and the receiver becomes its only owner; it is the right choice for work queues, results and signals that something has finished. A mutex **protects** data that stays in one place and that several goroutines look at; it is the right choice for caches, counters and shared state.

If you catch yourself setting up a goroutine just to hold a map and answer requests over channels, a mutex will probably be simpler. If you are locking and unlocking to pass a value from one goroutine to another, a channel will probably be clearer.
