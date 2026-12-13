package main

import "sync"

type Conta struct {
	mu    sync.Mutex
	saldo int
}

func (c *Conta) Saldo() int {
	c.mu.Lock()
	defer c.mu.Unlock()
	return c.saldo
}

// Confere e desconta sem travar.
func (c *Conta) Sacar(valor int) bool {
	if valor > c.saldo {
		return false
	}
	c.saldo -= valor
	return true
}
