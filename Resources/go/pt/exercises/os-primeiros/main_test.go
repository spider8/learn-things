package main

import (
	"fmt"
	"iter"
	"slices"
	"testing"
)

// semFim conta de 1 em diante e anota quantos valores produziu.
func semFim(produzidos *int) iter.Seq[int] {
	return func(yield func(int) bool) {
		for i := 1; ; i++ {
			*produzidos++
			if !yield(i) {
				return
			}
		}
	}
}

// Três de uma sequência sem fim
func TestCorta(t *testing.T) {
	var produzidos int
	confira(t, "os três primeiros", fmt.Sprint(slices.Collect(Primeiros(semFim(&produzidos), 3))), "[1 2 3]")
}

// Menos valores do que se pediu
func TestCurta(t *testing.T) {
	confira(t, "cinco de uma lista de dois", fmt.Sprint(slices.Collect(Primeiros(slices.Values([]string{"a", "b"}), 5))), "[a b]")
}

// Quem usa sai antes
func TestBreak(t *testing.T) {
	var produzidos, vistos int
	for v := range Primeiros(semFim(&produzidos), 10) {
		vistos = v
		if v == 2 {
			break
		}
	}
	confira(t, "o último valor visto", vistos, 2)
	confira(t, "valores produzidos até o break", produzidos, 2)
}

// Nada além do necessário é produzido
func TestSemSobra(t *testing.T) {
	var produzidos int
	slices.Collect(Primeiros(semFim(&produzidos), 3))
	confira(t, "valores produzidos para entregar 3", produzidos, 3)
	produzidos = 0
	slices.Collect(Primeiros(semFim(&produzidos), 0))
	confira(t, "valores produzidos para entregar 0", produzidos, 0)
	produzidos = 0
	confira(t, "só o primeiro", fmt.Sprint(slices.Collect(Primeiros(semFim(&produzidos), 1))), "[1]")
	confira(t, "valores produzidos para entregar 1", produzidos, 1)
}

// O iterador serve para mais de um laço
func TestDeNovo(t *testing.T) {
	seq := Primeiros(slices.Values([]int{7, 8, 9}), 2)
	slices.Collect(seq)
	confira(t, "a segunda vez", fmt.Sprint(slices.Collect(seq)), "[7 8]")
}
