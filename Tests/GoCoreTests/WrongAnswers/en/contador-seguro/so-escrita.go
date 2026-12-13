package main

import "sync"

type Counter struct {
	mu    sync.Mutex
	total int
}

func (c *Counter) Increment() {
	c.mu.Lock()
	defer c.mu.Unlock()
	c.total++
}

// Reads without the lock: the detector reports the race with whoever increments.
func (c *Counter) Value() int {
	return c.total
}
