package main

import (
	"sync"
	"testing"
)

// Uma goroutine só
func TestAlone(t *testing.T) {
	var c Counter
	c.Increment()
	c.Increment()
	check(t, "o valor depois de dois incrementos", c.Value(), 2)
}

// Cem goroutines, mil incrementos cada
func TestHundredGoroutines(t *testing.T) {
	var c Counter
	var wg sync.WaitGroup
	for range 100 {
		wg.Go(func() {
			for range 1000 {
				c.Increment()
			}
		})
	}
	wg.Wait()
	check(t, "o valor depois de 100 × 1000 incrementos", c.Value(), 100000)
}

// Lendo enquanto outras escrevem
func TestReadingAlong(t *testing.T) {
	var c Counter
	var wg sync.WaitGroup
	for range 20 {
		wg.Go(func() {
			for range 500 {
				c.Increment()
				_ = c.Value()
			}
		})
	}
	wg.Wait()
	check(t, "o valor final", c.Value(), 10000)
}
