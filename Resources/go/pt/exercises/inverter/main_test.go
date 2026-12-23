package main

import "testing"

// Quantidade par de elementos
func TestPar(t *testing.T) {
	v := []int{1, 2, 3, 4}
	Inverter(v)
	confira(t, "[1 2 3 4] invertida", v, []int{4, 3, 2, 1})
}

// Quantidade ímpar: o do meio fica
func TestImpar(t *testing.T) {
	v := []int{1, 2, 3, 4, 5}
	Inverter(v)
	confira(t, "[1 2 3 4 5] invertida", v, []int{5, 4, 3, 2, 1})
}

// Um elemento só, e nenhum
func TestPequenas(t *testing.T) {
	um := []int{7}
	Inverter(um)
	confira(t, "[7] invertida", um, []int{7})
	var vazia []int
	Inverter(vazia)
	confira(t, "len da vazia invertida", len(vazia), 0)
}

// Nenhuma outra slice é criada
func TestSemOutra(t *testing.T) {
	v := make([]int, 1000)
	confira(t, "slices criadas para inverter mil números", testing.AllocsPerRun(10, func() { Inverter(v) }), 0)
}

// Só o pedaço passado muda
func TestPedaco(t *testing.T) {
	v := []int{1, 2, 3, 4, 5}
	Inverter(v[1:4])
	confira(t, "[1 2 3 4 5] com o meio invertido", v, []int{1, 4, 3, 2, 5})
}
