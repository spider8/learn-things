package main

import "sync"

// Presenca conta as passagens de cada pessoa, vindas de várias goroutines.
type Presenca struct {
	mu    sync.Mutex
	vezes map[string]int
}

// NovaPresenca devolve uma lista vazia, pronta para uso.
func NovaPresenca() *Presenca {
	return &Presenca{vezes: map[string]int{}}
}

// Marcar anota uma passagem de nome.
func (p *Presenca) Marcar(nome string) {
	p.mu.Lock()
	defer p.mu.Unlock()
	p.vezes[nome]++
}

// Vezes devolve quantas passagens nome tem.
func (p *Presenca) Vezes(nome string) int {
	p.mu.Lock()
	defer p.mu.Unlock()
	return p.vezes[nome]
}
