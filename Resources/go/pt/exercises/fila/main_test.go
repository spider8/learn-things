package main

import "testing"

// A ordem de chegada
func TestOrdem(t *testing.T) {
	var f Fila[string]
	f.Entrar("Ana")
	f.Entrar("Bruno")
	f.Entrar("Carla")
	confira(t, "o tamanho com três", f.Tamanho(), 3)
	v, ok := f.Sair()
	confira(t, "a primeira a sair", v, "Ana")
	confira(t, "o ok da primeira saída", ok, true)
	v, _ = f.Sair()
	confira(t, "a segunda a sair", v, "Bruno")
	confira(t, "o tamanho depois de duas saídas", f.Tamanho(), 1)
}

// Fila vazia
func TestVazia(t *testing.T) {
	var f Fila[int]
	v, ok := f.Sair()
	confira(t, "Sair de uma fila vazia", v, 0)
	confira(t, "o ok de uma fila vazia", ok, false)
}

// Esvaziar e encher de novo
func TestDeNovo(t *testing.T) {
	var f Fila[float64]
	f.Entrar(1.5)
	f.Sair()
	f.Sair()
	f.Entrar(2.5)
	v, ok := f.Sair()
	confira(t, "o item depois de esvaziar", v, 2.5)
	confira(t, "o ok", ok, true)
}
