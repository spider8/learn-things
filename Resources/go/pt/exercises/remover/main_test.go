package main

import (
	"fmt"
	"testing"
)

// Do meio, e os outros na mesma ordem
func TestMeio(t *testing.T) {
	confira(t, "sem a posição 1", Remover([]string{"Ana", "Bia", "Caio", "Davi"}, 1), []string{"Ana", "Caio", "Davi"})
}

// O primeiro e o último
func TestPontas(t *testing.T) {
	confira(t, "sem a posição 0", Remover([]string{"Ana", "Bia", "Caio"}, 0), []string{"Bia", "Caio"})
	confira(t, "sem a posição 2", Remover([]string{"Ana", "Bia", "Caio"}, 2), []string{"Ana", "Bia"})
}

// O único
func TestUnico(t *testing.T) {
	confira(t, "len sem o único nome", len(Remover([]string{"Ana"}, 0)), 0)
}

// A slice recebida continua igual
func TestOriginal(t *testing.T) {
	nomes := []string{"Ana", "Bia", "Caio", "Davi"}
	Remover(nomes, 1)
	confira(t, "a original", nomes, []string{"Ana", "Bia", "Caio", "Davi"})
	Remover(nomes, 3)
	confira(t, "a original, sem tirar do meio", nomes, []string{"Ana", "Bia", "Caio", "Davi"})
}

// A devolvida não divide o array com a recebida
func TestIndependente(t *testing.T) {
	for i := range 3 {
		nomes := []string{"Ana", "Bia", "Caio"}
		menor := Remover(nomes, i)
		for j := range menor {
			menor[j] = "Zeca"
		}
		confira(t, fmt.Sprintf("a original depois de tirar a posição %d e mudar a devolvida", i), nomes, []string{"Ana", "Bia", "Caio"})
	}
}

// Só sai o da posição, mesmo com outro nome igual
func TestNomeRepetido(t *testing.T) {
	confira(t, "sem a posição 0", Remover([]string{"Ana", "Bia", "Ana"}, 0), []string{"Bia", "Ana"})
}
