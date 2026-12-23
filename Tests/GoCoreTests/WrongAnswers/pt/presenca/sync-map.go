package main

import (
	"sync"
	"sync/atomic"
)

type Presenca struct {
	m sync.Map
}

func NovaPresenca() *Presenca {
	return &Presenca{}
}

func (p *Presenca) Marcar(nome string) {
	v, _ := p.m.LoadOrStore(nome, new(atomic.Int64))
	v.(*atomic.Int64).Add(1)
}

func (p *Presenca) Vezes(nome string) int {
	v, ok := p.m.Load(nome)
	if !ok {
		return 0
	}
	return int(v.(*atomic.Int64).Load())
}
