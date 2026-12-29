package main

import (
	"fmt"
	"testing"
)

var out []int

// The values and the order
func TestValues(t *testing.T) {
	check(t, "Squares", fmt.Sprint(Squares([]int{3, -2, 5})), "[9 4 25]")
	check(t, "length, with an empty list", len(Squares(nil)), 0)
}

// The list you pass stays as it was
func TestOriginal(t *testing.T) {
	numbers := []int{3, 4}
	Squares(numbers)
	check(t, "the original list", fmt.Sprint(numbers), "[3 4]")
}

// One allocation for a thousand numbers
func TestAllocations(t *testing.T) {
	numbers := make([]int, 1000)
	allocations := testing.AllocsPerRun(20, func() { out = Squares(numbers) })
	check(t, "allocations for a thousand numbers", allocations, 1.0)
}
