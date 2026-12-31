package main

import "fmt"

// Status devolve "nota N" para quem está no mapa, e "sem nota" para quem não está.
func Status(grades map[string]int, name string) string {
	grade, ok := grades[name]
	if !ok {
		return "sem nota"
	}
	return fmt.Sprintf("nota %d", grade)
}
