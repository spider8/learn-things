package main

import "testing"

// Agrupa mantendo a ordem
func TestGroups(t *testing.T) {
	check(t, `ByInitial([ana Bia bruno Caio])`,
		ByInitial([]string{"ana", "Bia", "bruno", "Caio"}),
		map[string][]string{"A": {"ana"}, "B": {"Bia", "bruno"}, "C": {"Caio"}})
}

// A inicial acentuada é uma letra só
func TestAccent(t *testing.T) {
	check(t, `ByInitial([Álvaro éden])`,
		ByInitial([]string{"Álvaro", "éden"}),
		map[string][]string{"Á": {"Álvaro"}, "É": {"éden"}})
}

// Nomes vazios ficam de fora
func TestEmpty(t *testing.T) {
	check(t, `ByInitial(["" Davi ""])`, ByInitial([]string{"", "Davi", ""}), map[string][]string{"D": {"Davi"}})
}

// Dentro do grupo vale a ordem de chegada, e não a alfabética
func TestOrderOfArrival(t *testing.T) {
	check(t, `ByInitial([bruno Bia Beto])`, ByInitial([]string{"bruno", "Bia", "Beto"}), map[string][]string{"B": {"bruno", "Bia", "Beto"}})
}
