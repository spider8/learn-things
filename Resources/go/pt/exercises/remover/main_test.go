package main

import (
	"fmt"
	"testing"
)

// Do meio, e os outros na mesma ordem
func TestMiddle(t *testing.T) {
	check(t, "sem a posição 1", RemoveAt([]string{"Ana", "Bia", "Caio", "Davi"}, 1), []string{"Ana", "Caio", "Davi"})
}

// O primeiro e o último
func TestEnds(t *testing.T) {
	check(t, "sem a posição 0", RemoveAt([]string{"Ana", "Bia", "Caio"}, 0), []string{"Bia", "Caio"})
	check(t, "sem a posição 2", RemoveAt([]string{"Ana", "Bia", "Caio"}, 2), []string{"Ana", "Bia"})
}

// O único
func TestOnly(t *testing.T) {
	check(t, "len sem o único nome", len(RemoveAt([]string{"Ana"}, 0)), 0)
}

// A slice recebida continua igual
func TestOriginal(t *testing.T) {
	names := []string{"Ana", "Bia", "Caio", "Davi"}
	RemoveAt(names, 1)
	check(t, "a original", names, []string{"Ana", "Bia", "Caio", "Davi"})
	RemoveAt(names, 3)
	check(t, "a original, sem tirar do meio", names, []string{"Ana", "Bia", "Caio", "Davi"})
}

// A devolvida não divide o array com a recebida
func TestIndependent(t *testing.T) {
	for i := range 3 {
		names := []string{"Ana", "Bia", "Caio"}
		shorter := RemoveAt(names, i)
		for j := range shorter {
			shorter[j] = "Zeca"
		}
		check(t, fmt.Sprintf("a original depois de tirar a posição %d e mudar a devolvida", i), names, []string{"Ana", "Bia", "Caio"})
	}
}

// Só sai o da posição, mesmo com outro nome igual
func TestRepeatedName(t *testing.T) {
	check(t, "sem a posição 0", RemoveAt([]string{"Ana", "Bia", "Ana"}, 0), []string{"Bia", "Ana"})
}
