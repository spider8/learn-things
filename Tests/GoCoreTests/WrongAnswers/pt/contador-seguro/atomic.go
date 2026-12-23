package main

import "sync/atomic"

type Contador struct {
	total atomic.Int64
}

func (c *Contador) Incrementar() {
	c.total.Add(1)
}

func (c *Contador) Valor() int {
	return int(c.total.Load())
}
