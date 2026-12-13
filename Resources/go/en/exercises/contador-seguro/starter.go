package main

// Counter adds up calls coming from several goroutines.
type Counter struct {
	total int
}

// Increment adds one.
func (c *Counter) Increment() {
	c.total++
}

// Value returns the total.
func (c *Counter) Value() int {
	return c.total
}
