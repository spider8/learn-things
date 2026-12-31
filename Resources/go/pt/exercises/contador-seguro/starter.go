package main

// Counter soma chamadas vindas de várias goroutines.
type Counter struct {
	total int
}

// Increment soma um.
func (c *Counter) Increment() {
	c.total++
}

// Value devolve o total.
func (c *Counter) Value() int {
	return c.total
}
