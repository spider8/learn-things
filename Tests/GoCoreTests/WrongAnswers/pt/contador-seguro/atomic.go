package main

import "sync/atomic"

type Counter struct {
	total atomic.Int64
}

func (c *Counter) Increment() {
	c.total.Add(1)
}

func (c *Counter) Value() int {
	return int(c.total.Load())
}
