package main

import (
	"sync"
	"sync/atomic"
	"testing"
)

// Saques simples
func TestSimples(t *testing.T) {
	c := &Conta{saldo: 100}
	confira(t, "Sacar(30) com 100", c.Sacar(30), true)
	confira(t, "Sacar(80) com 70", c.Sacar(80), false)
	confira(t, "Sacar(70) com 70", c.Sacar(70), true)
	confira(t, "o saldo final", c.Saldo(), 0)
}

// Mil goroutines tentando sacar 10 de um saldo de 5000
func TestCorrida(t *testing.T) {
	c := &Conta{saldo: 5000}
	var aceitos atomic.Int64
	var wg sync.WaitGroup
	for range 1000 {
		wg.Go(func() {
			if c.Sacar(10) {
				aceitos.Add(1)
			}
		})
	}
	wg.Wait()
	confira(t, "saques aceitos", aceitos.Load(), int64(500))
	confira(t, "o saldo final", c.Saldo(), 0)
}
