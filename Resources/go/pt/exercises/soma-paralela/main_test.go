package main

import "testing"

// Uma lista comum
func TestComum(t *testing.T) {
	confira(t, "SomaParalela([1 2 3 4 5])", SomaParalela([]int{1, 2, 3, 4, 5}), 15)
}

// Uma lista grande
func TestGrande(t *testing.T) {
	v := make([]int, 1000)
	for i := range v {
		v[i] = i + 1
	}
	confira(t, "SomaParalela(1..1000)", SomaParalela(v), 500500)
}

// Vazia e de um elemento
func TestPequenas(t *testing.T) {
	confira(t, "SomaParalela(nil)", SomaParalela(nil), 0)
	confira(t, "SomaParalela([7])", SomaParalela([]int{7}), 7)
}
