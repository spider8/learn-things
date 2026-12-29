package main

import "testing"

// Os três primeiros, na ordem
func TestTres(t *testing.T) {
	confira(t, "pódio de cinco nomes", Podio([]string{"Ana", "Bia", "Caio", "Davi", "Eva"}), []string{"Ana", "Bia", "Caio"})
}

// Menos de três nomes: todos
func TestPoucos(t *testing.T) {
	confira(t, "pódio de dois nomes", Podio([]string{"Ana", "Bia"}), []string{"Ana", "Bia"})
	confira(t, "len do pódio de ninguém", len(Podio(nil)), 0)
}

// Um append no pódio não mexe na classificação
func TestAppend(t *testing.T) {
	nomes := []string{"Ana", "Bia", "Caio", "Davi", "Eva"}
	podio := append(Podio(nomes), "convidado")
	confira(t, "pódio com o convidado", podio, []string{"Ana", "Bia", "Caio", "convidado"})
	confira(t, "classificação depois do append", nomes, []string{"Ana", "Bia", "Caio", "Davi", "Eva"})
}

// Nem quando a lista curta tem capacidade sobrando
func TestAppendCurta(t *testing.T) {
	todos := []string{"Ana", "Bia", "Caio", "Davi"}
	_ = append(Podio(todos[:2]), "convidado")
	confira(t, "lista de onde saíram os dois nomes", todos, []string{"Ana", "Bia", "Caio", "Davi"})
}
