package main

import "sync"

type Contador struct {
	mu    sync.Mutex
	total int
}

func (c *Contador) Incrementar() {
	c.mu.Lock()
	defer c.mu.Unlock()
	c.total++
}

// A leitura sem trava: o detector acusa a corrida com quem incrementa.
func (c *Contador) Valor() int {
	return c.total
}
