package main

// Contador soma chamadas vindas de várias goroutines.
type Contador struct {
	total int
}

// Incrementar soma um.
func (c *Contador) Incrementar() {
	c.total++
}

// Valor devolve o total.
func (c *Contador) Valor() int {
	return c.total
}
