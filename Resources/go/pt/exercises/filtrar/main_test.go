package main

import (
	"strings"
	"testing"
)

// Números maiores que 10
func TestNumbers(t *testing.T) {
	big := Filter([]int{4, 12, 7, 30}, func(n int) bool { return n > 10 })
	check(t, "os maiores que 10 de [4 12 7 30]", big, []int{12, 30})
}

// Textos que começam com "go"
func TestStrings(t *testing.T) {
	g := Filter([]string{"gopher", "rust", "golang"}, func(s string) bool { return strings.HasPrefix(s, "go") })
	check(t, `os que começam com "go"`, g, []string{"gopher", "golang"})
}

// Structs
func TestStructs(t *testing.T) {
	type Product struct {
		Name  string
		Stock int
	}
	all := []Product{{"café", 0}, {"pão", 3}, {"leite", 0}}
	inStock := Filter(all, func(p Product) bool { return p.Stock > 0 })
	check(t, "os produtos com estoque", inStock, []Product{{"pão", 3}})
}

// A lista original fica como estava
func TestLeavesOriginal(t *testing.T) {
	original := []int{1, 20, 3, 40}
	Filter(original, func(n int) bool { return n > 10 })
	check(t, "a lista original depois de Filter", original, []int{1, 20, 3, 40})
}

// Nada passa
func TestNone(t *testing.T) {
	none := Filter([]int{1, 2, 3}, func(int) bool { return false })
	check(t, "len quando nada passa", len(none), 0)
}
