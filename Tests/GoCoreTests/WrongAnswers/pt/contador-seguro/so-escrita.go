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

// A leitura sem trava: o detector acusa a corrida com quem incrementa.
func (c *Counter) Value() int {
	return c.total
}
