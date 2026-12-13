package main

import (
	"sync"
	"testing"
)

// Uma goroutine só
func TestSozinho(t *testing.T) {
	var c Contador
	c.Incrementar()
	c.Incrementar()
	confira(t, "o valor depois de dois incrementos", c.Valor(), 2)
}

// Cem goroutines, mil incrementos cada
func TestCemGoroutines(t *testing.T) {
	var c Contador
	var wg sync.WaitGroup
	for range 100 {
		wg.Go(func() {
			for range 1000 {
				c.Incrementar()
			}
		})
	}
	wg.Wait()
	confira(t, "o valor depois de 100 × 1000 incrementos", c.Valor(), 100000)
}

// Lendo enquanto outras escrevem
func TestLendoJunto(t *testing.T) {
	var c Contador
	var wg sync.WaitGroup
	for range 20 {
		wg.Go(func() {
			for range 500 {
				c.Incrementar()
				_ = c.Valor()
			}
		})
	}
	wg.Wait()
	confira(t, "o valor final", c.Valor(), 10000)
}
