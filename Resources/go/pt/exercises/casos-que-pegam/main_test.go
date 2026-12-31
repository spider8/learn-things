package main

import "testing"

// failures conta as linhas da tabela em que a função devolve outra coisa.
func failures(shipping func(int) int) int {
	n := 0
	for _, c := range Cases() {
		if shipping(c.Value) != c.Want {
			n++
		}
	}
	return n
}

// A versão certa passa em todas as linhas
func TestCorrect(t *testing.T) {
	correct := func(value int) int {
		if value == 0 || value >= 100 {
			return 0
		}
		return 15
	}
	check(t, "a tabela tem alguma linha", len(Cases()) > 0, true)
	check(t, "linhas em que a versão certa é reprovada", failures(correct), 0)
}

// Pega quem cobra do pedido de 100
func TestChargesHundred(t *testing.T) {
	faulty := func(value int) int {
		if value == 0 || value > 100 {
			return 0
		}
		return 15
	}
	check(t, "alguma linha pega o defeito", failures(faulty) > 0, true)
}

// Pega quem dá o frete antes da hora
func TestFreeTooEarly(t *testing.T) {
	faulty := func(value int) int {
		if value == 0 || value >= 99 {
			return 0
		}
		return 15
	}
	check(t, "alguma linha pega o defeito", failures(faulty) > 0, true)
}

// Pega quem cobra do pedido vazio
func TestChargesEmpty(t *testing.T) {
	faulty := func(value int) int {
		if value >= 100 {
			return 0
		}
		return 15
	}
	check(t, "alguma linha pega o defeito", failures(faulty) > 0, true)
}

// Pega quem não cobra do menor pedido
func TestSkipsOne(t *testing.T) {
	faulty := func(value int) int {
		if value <= 1 || value >= 100 {
			return 0
		}
		return 15
	}
	check(t, "alguma linha pega o defeito", failures(faulty) > 0, true)
}
