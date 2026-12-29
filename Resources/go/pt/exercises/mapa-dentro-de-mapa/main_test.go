package main

import "testing"

// A loja já tem o seu mapa
func TestLojaConhecida(t *testing.T) {
	vendas := map[string]map[string]int{"Recife": {"café": 2}}
	Registrar(vendas, "Recife", "café", 3)
	Registrar(vendas, "Recife", "pão", 1)
	confira(t, "vendas", vendas, map[string]map[string]int{"Recife": {"café": 5, "pão": 1}})
}

// A primeira venda de uma loja nova
func TestLojaNova(t *testing.T) {
	vendas := map[string]map[string]int{}
	Registrar(vendas, "Olinda", "suco", 4)
	confira(t, "vendas", vendas, map[string]map[string]int{"Olinda": {"suco": 4}})
}

// Uma loja não mexe na outra, e a segunda venda não apaga a primeira
func TestVarias(t *testing.T) {
	vendas := map[string]map[string]int{}
	Registrar(vendas, "Olinda", "suco", 4)
	Registrar(vendas, "Recife", "suco", 1)
	Registrar(vendas, "Olinda", "café", 2)
	Registrar(vendas, "Olinda", "suco", 1)
	confira(t, "vendas", vendas, map[string]map[string]int{"Olinda": {"suco": 5, "café": 2}, "Recife": {"suco": 1}})
}
