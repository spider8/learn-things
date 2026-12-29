package main

import "testing"

// reprovados conta as linhas da tabela em que a função devolve outra coisa.
func reprovados(frete func(int) int) int {
	n := 0
	for _, c := range Casos() {
		if frete(c.Valor) != c.Quero {
			n++
		}
	}
	return n
}

// A versão certa passa em todas as linhas
func TestCerta(t *testing.T) {
	certa := func(valor int) int {
		if valor == 0 || valor >= 100 {
			return 0
		}
		return 15
	}
	confira(t, "a tabela tem alguma linha", len(Casos()) > 0, true)
	confira(t, "linhas em que a versão certa é reprovada", reprovados(certa), 0)
}

// Pega quem cobra do pedido de 100
func TestCobraDeCem(t *testing.T) {
	defeito := func(valor int) int {
		if valor == 0 || valor > 100 {
			return 0
		}
		return 15
	}
	confira(t, "alguma linha pega o defeito", reprovados(defeito) > 0, true)
}

// Pega quem dá o frete antes da hora
func TestGratisAntes(t *testing.T) {
	defeito := func(valor int) int {
		if valor == 0 || valor >= 99 {
			return 0
		}
		return 15
	}
	confira(t, "alguma linha pega o defeito", reprovados(defeito) > 0, true)
}

// Pega quem cobra do pedido vazio
func TestCobraDoVazio(t *testing.T) {
	defeito := func(valor int) int {
		if valor >= 100 {
			return 0
		}
		return 15
	}
	confira(t, "alguma linha pega o defeito", reprovados(defeito) > 0, true)
}

// Pega quem não cobra do menor pedido
func TestNaoCobraDeUm(t *testing.T) {
	defeito := func(valor int) int {
		if valor <= 1 || valor >= 100 {
			return 0
		}
		return 15
	}
	confira(t, "alguma linha pega o defeito", reprovados(defeito) > 0, true)
}
