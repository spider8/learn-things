package main

type Contador struct {
	total int
}

// Só o Incrementar ganhou ponteiro: Zerar continua mexendo numa cópia.
func (c *Contador) Incrementar() {
	c.total++
}

func (c Contador) Zerar() {
	c.total = 0
}

func (c Contador) Valor() int {
	return c.total
}
