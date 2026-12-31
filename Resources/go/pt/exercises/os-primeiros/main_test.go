package main

import (
	"fmt"
	"iter"
	"slices"
	"testing"
)

// endless conta de 1 em diante e anota quantos valores produziu.
func endless(produced *int) iter.Seq[int] {
	return func(yield func(int) bool) {
		for i := 1; ; i++ {
			*produced++
			if !yield(i) {
				return
			}
		}
	}
}

// Três de uma sequência sem fim
func TestCuts(t *testing.T) {
	var produced int
	check(t, "os três primeiros", fmt.Sprint(slices.Collect(First(endless(&produced), 3))), "[1 2 3]")
}

// Menos valores do que se pediu
func TestShort(t *testing.T) {
	check(t, "cinco de uma lista de dois", fmt.Sprint(slices.Collect(First(slices.Values([]string{"a", "b"}), 5))), "[a b]")
}

// Quem usa sai antes
func TestBreak(t *testing.T) {
	var produced, seen int
	for v := range First(endless(&produced), 10) {
		seen = v
		if v == 2 {
			break
		}
	}
	check(t, "o último valor visto", seen, 2)
	check(t, "valores produzidos até o break", produced, 2)
}

// Nada além do necessário é produzido
func TestNothingExtra(t *testing.T) {
	var produced int
	slices.Collect(First(endless(&produced), 3))
	check(t, "valores produzidos para entregar 3", produced, 3)
	produced = 0
	slices.Collect(First(endless(&produced), 0))
	check(t, "valores produzidos para entregar 0", produced, 0)
	produced = 0
	check(t, "só o primeiro", fmt.Sprint(slices.Collect(First(endless(&produced), 1))), "[1]")
	check(t, "valores produzidos para entregar 1", produced, 1)
}

// O iterador serve para mais de um laço
func TestAgain(t *testing.T) {
	seq := First(slices.Values([]int{7, 8, 9}), 2)
	slices.Collect(seq)
	check(t, "a segunda vez", fmt.Sprint(slices.Collect(seq)), "[7 8]")
}
