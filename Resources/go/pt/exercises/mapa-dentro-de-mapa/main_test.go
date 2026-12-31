package main

import "testing"

// A loja já tem o seu mapa
func TestKnownStore(t *testing.T) {
	sales := map[string]map[string]int{"Recife": {"café": 2}}
	Record(sales, "Recife", "café", 3)
	Record(sales, "Recife", "pão", 1)
	check(t, "vendas", sales, map[string]map[string]int{"Recife": {"café": 5, "pão": 1}})
}

// A primeira venda de uma loja nova
func TestNewStore(t *testing.T) {
	sales := map[string]map[string]int{}
	Record(sales, "Olinda", "suco", 4)
	check(t, "vendas", sales, map[string]map[string]int{"Olinda": {"suco": 4}})
}

// Uma loja não mexe na outra, e a segunda venda não apaga a primeira
func TestSeveral(t *testing.T) {
	sales := map[string]map[string]int{}
	Record(sales, "Olinda", "suco", 4)
	Record(sales, "Recife", "suco", 1)
	Record(sales, "Olinda", "café", 2)
	Record(sales, "Olinda", "suco", 1)
	check(t, "vendas", sales, map[string]map[string]int{"Olinda": {"suco": 5, "café": 2}, "Recife": {"suco": 1}})
}
