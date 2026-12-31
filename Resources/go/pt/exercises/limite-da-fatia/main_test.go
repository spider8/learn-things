package main

import "testing"

// Os três primeiros, na ordem
func TestThree(t *testing.T) {
	check(t, "pódio de cinco nomes", Podium([]string{"Ana", "Bia", "Caio", "Davi", "Eva"}), []string{"Ana", "Bia", "Caio"})
}

// Menos de três nomes: todos
func TestFew(t *testing.T) {
	check(t, "pódio de dois nomes", Podium([]string{"Ana", "Bia"}), []string{"Ana", "Bia"})
	check(t, "len do pódio de ninguém", len(Podium(nil)), 0)
}

// Um append no pódio não mexe na classificação
func TestAppend(t *testing.T) {
	names := []string{"Ana", "Bia", "Caio", "Davi", "Eva"}
	podium := append(Podium(names), "convidado")
	check(t, "pódio com o convidado", podium, []string{"Ana", "Bia", "Caio", "convidado"})
	check(t, "classificação depois do append", names, []string{"Ana", "Bia", "Caio", "Davi", "Eva"})
}

// Nem quando a lista curta tem capacidade sobrando
func TestShortAppend(t *testing.T) {
	everyone := []string{"Ana", "Bia", "Caio", "Davi"}
	_ = append(Podium(everyone[:2]), "convidado")
	check(t, "lista de onde saíram os dois nomes", everyone, []string{"Ana", "Bia", "Caio", "Davi"})
}
