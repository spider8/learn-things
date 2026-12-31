package main

// Counter conta quantas vezes Increment foi chamado.
type Counter struct {
	total int
}

// Increment soma um ao contador.
func (c *Counter) Increment() {
	c.total++
}

// Reset volta o contador a zero.
func (c *Counter) Reset() {
	c.total = 0
}

// Lê de uma cópia, e não do ponteiro.
func (c Counter) Value() int {
	return c.total
}
