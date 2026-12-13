package main

import (
	"fmt"
	"sync"
)

type Conta struct {
	mu    sync.Mutex
	saldo int
}

func (c *Conta) Sacar(valor int) bool {
	c.mu.Lock()
	if valor > c.saldo {
		return false
	}
	c.saldo -= valor
	c.mu.Unlock()
	return true
}

func main() {
	c := &Conta{saldo: 100}
	fmt.Println(c.Sacar(500))
	fmt.Println(c.Sacar(50))
}
