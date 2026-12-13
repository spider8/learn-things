package main

import (
	"sync"
	"testing"
)

// A single goroutine
func TestAlone(t *testing.T) {
	var c Counter
	c.Increment()
	c.Increment()
	check(t, "the value after two increments", c.Value(), 2)
}

// A hundred goroutines, a thousand increments each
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
	check(t, "the value after 100 × 1000 increments", c.Value(), 100000)
}

// Reading while others write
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
	check(t, "the final value", c.Value(), 10000)
}
