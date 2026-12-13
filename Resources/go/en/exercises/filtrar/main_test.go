package main

import (
	"strings"
	"testing"
)

// Numbers greater than 10
func TestNumbers(t *testing.T) {
	big := Filter([]int{4, 12, 7, 30}, func(n int) bool { return n > 10 })
	check(t, "the ones greater than 10 in [4 12 7 30]", big, []int{12, 30})
}

// Strings that start with "go"
func TestStrings(t *testing.T) {
	g := Filter([]string{"gopher", "rust", "golang"}, func(s string) bool { return strings.HasPrefix(s, "go") })
	check(t, `the ones that start with "go"`, g, []string{"gopher", "golang"})
}

// Structs
func TestStructs(t *testing.T) {
	type Product struct {
		Name  string
		Stock int
	}
	all := []Product{{"coffee", 0}, {"bread", 3}, {"milk", 0}}
	inStock := Filter(all, func(p Product) bool { return p.Stock > 0 })
	check(t, "the products in stock", inStock, []Product{{"bread", 3}})
}

// The original list stays as it was
func TestLeavesOriginal(t *testing.T) {
	original := []int{1, 20, 3, 40}
	Filter(original, func(n int) bool { return n > 10 })
	check(t, "the original list after Filter", original, []int{1, 20, 3, 40})
}

// Nothing passes
func TestNone(t *testing.T) {
	none := Filter([]int{1, 2, 3}, func(int) bool { return false })
	check(t, "len when nothing passes", len(none), 0)
}
