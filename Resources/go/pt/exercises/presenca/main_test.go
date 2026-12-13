package main

import (
	"sync"
	"testing"
)

// Uma catraca só
func TestUmaCatraca(t *testing.T) {
	p := NovaPresenca()
	p.Marcar("Ana")
	p.Marcar("Ana")
	p.Marcar("Bruno")
	confira(t, `Vezes("Ana")`, p.Vezes("Ana"), 2)
	confira(t, `Vezes("Bruno")`, p.Vezes("Bruno"), 1)
	confira(t, `Vezes("Carla")`, p.Vezes("Carla"), 0)
}

// Cinquenta catracas ao mesmo tempo
func TestMuitasCatracas(t *testing.T) {
	p := NovaPresenca()
	nomes := []string{"Ana", "Bruno", "Carla", "Davi"}
	var wg sync.WaitGroup
	for range 50 {
		wg.Go(func() {
			for range 200 {
				for _, n := range nomes {
					p.Marcar(n)
				}
			}
		})
	}
	wg.Wait()
	for _, n := range nomes {
		confira(t, "Vezes("+n+")", p.Vezes(n), 10000)
	}
}

// Consultar enquanto as catracas marcam
func TestLendoJunto(t *testing.T) {
	p := NovaPresenca()
	var wg sync.WaitGroup
	for range 20 {
		wg.Go(func() {
			for range 200 {
				p.Marcar("Ana")
				_ = p.Vezes("Ana")
			}
		})
	}
	wg.Wait()
	confira(t, `Vezes("Ana")`, p.Vezes("Ana"), 4000)
}
