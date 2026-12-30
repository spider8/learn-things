package main

import "testing"

// Agrupa mantendo a ordem
func TestAgrupa(t *testing.T) {
	confira(t, `PorInicial([ana Bia bruno Caio])`,
		PorInicial([]string{"ana", "Bia", "bruno", "Caio"}),
		map[string][]string{"A": {"ana"}, "B": {"Bia", "bruno"}, "C": {"Caio"}})
}

// A inicial acentuada é uma letra só
func TestAcento(t *testing.T) {
	confira(t, `PorInicial([Álvaro éden])`,
		PorInicial([]string{"Álvaro", "éden"}),
		map[string][]string{"Á": {"Álvaro"}, "É": {"éden"}})
}

// Nomes vazios ficam de fora
func TestVazios(t *testing.T) {
	confira(t, `PorInicial(["" Davi ""])`, PorInicial([]string{"", "Davi", ""}), map[string][]string{"D": {"Davi"}})
}

// Dentro do grupo vale a ordem de chegada, e não a alfabética
func TestOrdemDeChegada(t *testing.T) {
	confira(t, `PorInicial([bruno Bia Beto])`, PorInicial([]string{"bruno", "Bia", "Beto"}), map[string][]string{"B": {"bruno", "Bia", "Beto"}})
}
