package main

import "testing"

// Groups while keeping the order
func TestGroups(t *testing.T) {
	check(t, `ByInitial([ana Bia bruno Caio])`,
		ByInitial([]string{"ana", "Bia", "bruno", "Caio"}),
		map[string][]string{"A": {"ana"}, "B": {"Bia", "bruno"}, "C": {"Caio"}})
}

// An accented initial is a single letter
func TestAccent(t *testing.T) {
	check(t, `ByInitial([Álvaro émile])`,
		ByInitial([]string{"Álvaro", "émile"}),
		map[string][]string{"Á": {"Álvaro"}, "É": {"émile"}})
}

// Empty names are left out
func TestEmpty(t *testing.T) {
	check(t, `ByInitial(["" Davi ""])`, ByInitial([]string{"", "Davi", ""}), map[string][]string{"D": {"Davi"}})
}

// Inside a group, the order is the one of arrival, and not the alphabetical one
func TestOrderOfArrival(t *testing.T) {
	check(t, `ByInitial([bruno Bia Beth])`, ByInitial([]string{"bruno", "Bia", "Beth"}), map[string][]string{"B": {"bruno", "Bia", "Beth"}})
}
