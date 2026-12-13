package main

import (
	"strings"
	"testing"
)

// Números maiores que 10
func TestNumeros(t *testing.T) {
	maiores := Filtrar([]int{4, 12, 7, 30}, func(n int) bool { return n > 10 })
	confira(t, "os maiores que 10 de [4 12 7 30]", maiores, []int{12, 30})
}

// Textos que começam com "go"
func TestTextos(t *testing.T) {
	g := Filtrar([]string{"gopher", "rust", "golang"}, func(s string) bool { return strings.HasPrefix(s, "go") })
	confira(t, `os que começam com "go"`, g, []string{"gopher", "golang"})
}

// Structs
func TestStructs(t *testing.T) {
	type Produto struct {
		Nome    string
		Estoque int
	}
	todos := []Produto{{"café", 0}, {"pão", 3}, {"leite", 0}}
	comEstoque := Filtrar(todos, func(p Produto) bool { return p.Estoque > 0 })
	confira(t, "os produtos com estoque", comEstoque, []Produto{{"pão", 3}})
}

// A lista original fica como estava
func TestNaoMexe(t *testing.T) {
	original := []int{1, 20, 3, 40}
	Filtrar(original, func(n int) bool { return n > 10 })
	confira(t, "a lista original depois de Filtrar", original, []int{1, 20, 3, 40})
}

// Nada passa
func TestNenhum(t *testing.T) {
	nada := Filtrar([]int{1, 2, 3}, func(int) bool { return false })
	confira(t, "len quando nada passa", len(nada), 0)
}
