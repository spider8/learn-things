package main

type Counter struct {
	total int
}

// Só o Increment ganhou ponteiro: Zerar continua mexendo numa cópia.
func (c *Counter) Increment() {
	c.total++
}

func (c Counter) Reset() {
	c.total = 0
}

func (c Counter) Value() int {
	return c.total
}
