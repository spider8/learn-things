package main

import (
	"runtime"
	"sync/atomic"
	"testing"
	"time"
)

// An ordinary list
func TestOrdinary(t *testing.T) {
	check(t, "SumOfSquares([1 2 3 4])", SumOfSquares([]int{1, 2, 3, 4}), 30)
	check(t, "SumOfSquares(nil)", SumOfSquares(nil), 0)
}

// A thousand times in a row, with a single slot to run in
func TestEveryTime(t *testing.T) {
	t.Cleanup(func() { runtime.GOMAXPROCS(runtime.NumCPU()) })
	runtime.GOMAXPROCS(1)
	wrong := 0
	for range 1000 {
		if SumOfSquares([]int{1, 2, 3}) != 14 {
			wrong++
		}
	}
	check(t, "wrong sums out of a thousand", wrong, 0)
}

// Waits as long as it takes, with all of them at the same time
func TestAllTogether(t *testing.T) {
	original := square
	t.Cleanup(func() { square = original })
	var started atomic.Int64
	all := make(chan struct{})
	square = func(n int) int {
		if started.Add(1) == 5 {
			close(all)
		}
		select {
		case <-all:
		case <-time.After(200 * time.Millisecond):
		}
		time.Sleep(100 * time.Millisecond)
		return original(n)
	}
	start := time.Now()
	check(t, "SumOfSquares([1 2 3 4 5])", SumOfSquares([]int{1, 2, 3, 4, 5}), 55)
	check(t, "the five ran at the same time", time.Since(start) < 450*time.Millisecond, true)
}
