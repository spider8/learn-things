package main

import "sync"

// Conta é um saldo que várias goroutines usam ao mesmo tempo.
type Conta struct {
	mu    sync.Mutex
	saldo int
}

// Saldo devolve o saldo atual.
func (c *Conta) Saldo() int {
	c.mu.Lock()
	defer c.mu.Unlock()
	return c.saldo
}

// Sacar tira valor do saldo, ou devolve false quando ele não cobre.
func (c *Conta) Sacar(valor int) bool {
	c.mu.Lock()
	defer c.mu.Unlock()
	if valor > c.Saldo() {
		return false
	}
	c.saldo -= valor
	return true
}
