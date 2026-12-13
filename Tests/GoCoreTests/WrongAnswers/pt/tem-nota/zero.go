package main

import "fmt"

// Trata a nota zero como ausente.
func Situacao(notas map[string]int, nome string) string {
	if notas[nome] == 0 {
		return "sem nota"
	}
	return fmt.Sprintf("nota %d", notas[nome])
}
