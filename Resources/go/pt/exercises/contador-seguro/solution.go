package main

import "sync"

// Contador soma chamadas vindas de várias goroutines.
type Contador struct {
	mu    sync.Mutex
	total int
}

// Incrementar soma um.
func (c *Contador) Incrementar() {
	c.mu.Lock()
	defer c.mu.Unlock()
	c.total++
}

// Valor devolve o total.
func (c *Contador) Valor() int {
	c.mu.Lock()
	defer c.mu.Unlock()
	return c.total
}
