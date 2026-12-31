package main

import "testing"

// Cinco acertos e dois erros
func TestFiveAndTwo(t *testing.T) {
	check(t, "Score(5, 2)", Score(5, 2), 13)
}

// Sem erros, só os acertos contam
func TestNoMisses(t *testing.T) {
	check(t, "Score(4, 0)", Score(4, 0), 12)
}

// Os pontos podem ficar negativos
func TestNegative(t *testing.T) {
	check(t, "Score(0, 3)", Score(0, 3), -3)
}
