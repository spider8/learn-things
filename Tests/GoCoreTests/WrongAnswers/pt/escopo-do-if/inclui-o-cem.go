package main

import "fmt"

// Band devolve "alta" ou "normal", seguido do dobro do valor.
func Band(value int) string {
	double := value * 2
	if double >= 100 {
		return fmt.Sprintf("alta %d", double)
	}
	return fmt.Sprintf("normal %d", double)
}
