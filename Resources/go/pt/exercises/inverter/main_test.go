package main

import "testing"

// Quantidade par de elementos
func TestEven(t *testing.T) {
	v := []int{1, 2, 3, 4}
	Reverse(v)
	check(t, "[1 2 3 4] invertida", v, []int{4, 3, 2, 1})
}

// Quantidade ímpar: o do meio fica
func TestOdd(t *testing.T) {
	v := []int{1, 2, 3, 4, 5}
	Reverse(v)
	check(t, "[1 2 3 4 5] invertida", v, []int{5, 4, 3, 2, 1})
}

// Um elemento só, e nenhum
func TestSmall(t *testing.T) {
	one := []int{7}
	Reverse(one)
	check(t, "[7] invertida", one, []int{7})
	var empty []int
	Reverse(empty)
	check(t, "len da vazia invertida", len(empty), 0)
}

// Nenhuma outra slice é criada
func TestNoOther(t *testing.T) {
	v := make([]int, 1000)
	check(t, "slices criadas para inverter mil números", testing.AllocsPerRun(10, func() { Reverse(v) }), 0)
}

// Só o pedaço passado muda
func TestPart(t *testing.T) {
	v := []int{1, 2, 3, 4, 5}
	Reverse(v[1:4])
	check(t, "[1 2 3 4 5] com o meio invertido", v, []int{1, 4, 3, 2, 5})
}
