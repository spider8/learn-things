package main

// Contador conta quantas vezes Incrementar foi chamado.
type Contador struct {
	total int
}

// Incrementar soma um ao contador.
func (c *Contador) Incrementar() {
	c.total++
}

// Zerar volta o contador a zero.
func (c *Contador) Zerar() {
	c.total = 0
}

// Lê de uma cópia, e não do ponteiro.
func (c Contador) Valor() int {
	return c.total
}
