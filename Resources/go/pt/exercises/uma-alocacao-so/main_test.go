package main

import (
	"fmt"
	"testing"
)

var out []int

// Os valores e a ordem
func TestValues(t *testing.T) {
	check(t, "Squares", fmt.Sprint(Squares([]int{3, -2, 5})), "[9 4 25]")
	check(t, "tamanho, com a lista vazia", len(Squares(nil)), 0)
}

// A lista recebida fica como estava
func TestOriginal(t *testing.T) {
	numbers := []int{3, 4}
	Squares(numbers)
	check(t, "a lista original", fmt.Sprint(numbers), "[3 4]")
}

// Uma alocação para mil números
func TestAllocations(t *testing.T) {
	numbers := make([]int, 1000)
	allocations := testing.AllocsPerRun(20, func() { out = Squares(numbers) })
	check(t, "alocações para mil números", allocations, 1.0)
}
