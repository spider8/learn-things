package main

import "fmt"

// Situacao devolve "nota N" para quem está no mapa, e "sem nota" para quem não está.
func Situacao(notas map[string]int, nome string) string {
	nota, ok := notas[nome]
	if !ok {
		return "sem nota"
	}
	return fmt.Sprintf("nota %d", nota)
}
