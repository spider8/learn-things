package main

import "fmt"

// Faixa devolve "alta" ou "normal", seguido do dobro do valor.
func Faixa(valor int) string {
	dobro := valor * 2
	if dobro >= 100 {
		return fmt.Sprintf("alta %d", dobro)
	}
	return fmt.Sprintf("normal %d", dobro)
}
