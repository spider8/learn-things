package main

import (
	"testing"
	"time"
)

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

// As duas metades são somadas ao mesmo tempo
func TestAoMesmoTempo(t *testing.T) {
	original := somar
	t.Cleanup(func() { somar = original })
	comecou := make(chan []int, 2)
	liberar := make(chan struct{})
	somar = func(v []int) int {
		select {
		case comecou <- v:
		default:
		}
		<-liberar
		return original(v)
	}

	total := make(chan int, 1)
	go func() { total <- SomaParalela([]int{1, 2, 3, 4, 5, 6}) }()

	var metades [][]int
	prazo := time.After(time.Second)
espera:
	for len(metades) < 2 {
		select {
		case m := <-comecou:
			metades = append(metades, m)
		case <-prazo:
			break espera
		}
	}
	close(liberar)

	confira(t, "chamadas de somar rodando juntas", len(metades), 2)
	if len(metades) == 2 {
		confira(t, "tamanho de cada metade", []int{len(metades[0]), len(metades[1])}, []int{3, 3})
	}
	confira(t, "SomaParalela([1 2 3 4 5 6])", <-total, 21)
}
