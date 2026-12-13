package main

import "sync"

type Presenca struct {
	mu    sync.Mutex
	vezes map[string]int
}

func NovaPresenca() *Presenca {
	return &Presenca{vezes: map[string]int{}}
}

func (p *Presenca) Marcar(nome string) {
	p.mu.Lock()
	defer p.mu.Unlock()
	p.vezes[nome]++
}

func (p *Presenca) Vezes(nome string) int {
	return p.vezes[nome]
}
