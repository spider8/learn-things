package main

import "testing"

// Textos pelo tamanho
func TestStrings(t *testing.T) {
	groups := Group([]string{"ana", "alex", "bia"}, func(s string) int { return len(s) })
	check(t, "grupos", groups, map[int][]string{3: {"ana", "bia"}, 4: {"alex"}})
}

// Números por um bool, na ordem da lista
func TestNumbers(t *testing.T) {
	groups := Group([]int{5, 2, 9, 4, 1}, func(n int) bool { return n%2 == 0 })
	check(t, "grupos", groups, map[bool][]int{true: {2, 4}, false: {5, 9, 1}})
}

// A chave também pode ser uma struct, e ela é pedida uma vez por item
func TestStruct(t *testing.T) {
	type date struct{ year, month int }
	type sale struct {
		date  date
		value int
	}
	calls := 0
	sales := []sale{{date{2026, 1}, 10}, {date{2026, 2}, 20}, {date{2026, 1}, 30}}
	groups := Group(sales, func(s sale) date { calls++; return s.date })
	check(t, "vendas de janeiro", len(groups[date{2026, 1}]), 2)
	check(t, "vendas de fevereiro", len(groups[date{2026, 2}]), 1)
	check(t, "chamadas a chave", calls, 3)
}

// Uma lista vazia não tem grupo nenhum
func TestEmpty(t *testing.T) {
	check(t, "quantos grupos", len(Group([]int{}, func(n int) int { return n })), 0)
}
