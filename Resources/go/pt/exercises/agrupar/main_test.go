package main

import "testing"

// Textos pelo tamanho
func TestTextos(t *testing.T) {
	grupos := Agrupar([]string{"ana", "alex", "bia"}, func(s string) int { return len(s) })
	confira(t, "grupos", grupos, map[int][]string{3: {"ana", "bia"}, 4: {"alex"}})
}

// Números por um bool, na ordem da lista
func TestNumeros(t *testing.T) {
	grupos := Agrupar([]int{5, 2, 9, 4, 1}, func(n int) bool { return n%2 == 0 })
	confira(t, "grupos", grupos, map[bool][]int{true: {2, 4}, false: {5, 9, 1}})
}

// A chave também pode ser uma struct, e ela é pedida uma vez por item
func TestStruct(t *testing.T) {
	type data struct{ ano, mes int }
	type venda struct {
		data  data
		valor int
	}
	chamadas := 0
	vendas := []venda{{data{2026, 1}, 10}, {data{2026, 2}, 20}, {data{2026, 1}, 30}}
	grupos := Agrupar(vendas, func(v venda) data { chamadas++; return v.data })
	confira(t, "vendas de janeiro", len(grupos[data{2026, 1}]), 2)
	confira(t, "vendas de fevereiro", len(grupos[data{2026, 2}]), 1)
	confira(t, "chamadas a chave", chamadas, 3)
}

// Uma lista vazia não tem grupo nenhum
func TestVazia(t *testing.T) {
	confira(t, "quantos grupos", len(Agrupar([]int{}, func(n int) int { return n })), 0)
}
