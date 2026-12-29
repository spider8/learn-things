package main

import (
	"fmt"
	"testing"
)

var saida []int

// Os valores e a ordem
func TestValores(t *testing.T) {
	confira(t, "Quadrados", fmt.Sprint(Quadrados([]int{3, -2, 5})), "[9 4 25]")
	confira(t, "tamanho, com a lista vazia", len(Quadrados(nil)), 0)
}

// A lista recebida fica como estava
func TestOriginal(t *testing.T) {
	numeros := []int{3, 4}
	Quadrados(numeros)
	confira(t, "a lista original", fmt.Sprint(numeros), "[3 4]")
}

// Uma alocação para mil números
func TestAlocacoes(t *testing.T) {
	numeros := make([]int, 1000)
	alocacoes := testing.AllocsPerRun(20, func() { saida = Quadrados(numeros) })
	confira(t, "alocações para mil números", alocacoes, 1.0)
}
