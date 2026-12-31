package main

import "sync"

// Counter soma chamadas vindas de várias goroutines.
type Counter struct {
	mu    sync.Mutex
	total int
}

// Increment soma um.
func (c *Counter) Increment() {
	c.mu.Lock()
	defer c.mu.Unlock()
	c.total++
}

// Value devolve o total.
func (c *Counter) Value() int {
	c.mu.Lock()
	defer c.mu.Unlock()
	return c.total
}
