package main

import (
	"fmt"
	"slices"
	"testing"
)

// A contagem inteira
func TestWhole(t *testing.T) {
	check(t, "Countdown(4)", fmt.Sprint(slices.Collect(Countdown(4))), "[4 3 2 1]")
	check(t, "quantos valores em Countdown(0)", len(slices.Collect(Countdown(0))), 0)
}

// Sair no meio
func TestBreak(t *testing.T) {
	var seen []int
	for v := range Countdown(10) {
		seen = append(seen, v)
		if v == 8 {
			break
		}
	}
	check(t, "os valores até o break", fmt.Sprint(seen), "[10 9 8]")
}

// O mesmo iterador, percorrido de novo, começa do começo
func TestAgain(t *testing.T) {
	seq := Countdown(3)
	check(t, "a primeira vez", fmt.Sprint(slices.Collect(seq)), "[3 2 1]")
	check(t, "a segunda vez", fmt.Sprint(slices.Collect(seq)), "[3 2 1]")
}
