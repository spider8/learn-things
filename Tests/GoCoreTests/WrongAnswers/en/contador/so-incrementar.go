package main

type Counter struct {
	total int
}

// Only Increment got a pointer: Reset still works on a copy.
func (c *Counter) Increment() {
	c.total++
}

func (c Counter) Reset() {
	c.total = 0
}

func (c Counter) Value() int {
	return c.total
}
