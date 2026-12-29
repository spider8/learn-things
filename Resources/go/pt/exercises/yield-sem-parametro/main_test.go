package main

import (
	"fmt"
	"slices"
	"testing"
)

// A contagem inteira
func TestInteira(t *testing.T) {
	confira(t, "Regressiva(4)", fmt.Sprint(slices.Collect(Regressiva(4))), "[4 3 2 1]")
	confira(t, "quantos valores em Regressiva(0)", len(slices.Collect(Regressiva(0))), 0)
}

// Sair no meio
func TestBreak(t *testing.T) {
	var vistos []int
	for v := range Regressiva(10) {
		vistos = append(vistos, v)
		if v == 8 {
			break
		}
	}
	confira(t, "os valores até o break", fmt.Sprint(vistos), "[10 9 8]")
}

// O mesmo iterador, percorrido de novo, começa do começo
func TestDeNovo(t *testing.T) {
	seq := Regressiva(3)
	confira(t, "a primeira vez", fmt.Sprint(slices.Collect(seq)), "[3 2 1]")
	confira(t, "a segunda vez", fmt.Sprint(slices.Collect(seq)), "[3 2 1]")
}
