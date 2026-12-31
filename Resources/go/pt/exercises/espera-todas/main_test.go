package main

import (
	"runtime"
	"sync/atomic"
	"testing"
	"time"
)

// Uma lista comum
func TestOrdinary(t *testing.T) {
	check(t, "SumOfSquares([1 2 3 4])", SumOfSquares([]int{1, 2, 3, 4}), 30)
	check(t, "SumOfSquares(nil)", SumOfSquares(nil), 0)
}

// Mil vezes seguidas, com uma vaga só para rodar
func TestEveryTime(t *testing.T) {
	t.Cleanup(func() { runtime.GOMAXPROCS(runtime.NumCPU()) })
	runtime.GOMAXPROCS(1)
	wrong := 0
	for range 1000 {
		if SumOfSquares([]int{1, 2, 3}) != 14 {
			wrong++
		}
	}
	check(t, "somas erradas em mil", wrong, 0)
}

// Espera o tempo que for preciso, com todas ao mesmo tempo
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
	check(t, "as cinco calcularam ao mesmo tempo", time.Since(start) < 450*time.Millisecond, true)
}
