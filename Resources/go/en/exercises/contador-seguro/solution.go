package main

import "sync"

// Counter adds up calls coming from several goroutines.
type Counter struct {
	mu    sync.Mutex
	total int
}

// Increment adds one.
func (c *Counter) Increment() {
	c.mu.Lock()
	defer c.mu.Unlock()
	c.total++
}

// Value returns the total.
func (c *Counter) Value() int {
	c.mu.Lock()
	defer c.mu.Unlock()
	return c.total
}
