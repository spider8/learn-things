package main

// Counter counts how many times Increment was called.
type Counter struct {
	total int
}

// Increment adds one to the counter.
func (c *Counter) Increment() {
	c.total++
}

// Reset brings the counter back to zero.
func (c *Counter) Reset() {
	c.total = 0
}

// Reads from a copy, not from the pointer.
func (c Counter) Value() int {
	return c.total
}
