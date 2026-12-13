// Faça compilar: a última linha usa uma variável que já deixou de existir.

package main

import "fmt"

// Faixa devolve "alta" ou "normal", seguido do dobro do valor.
func Faixa(valor int) string {
	if dobro := valor * 2; dobro > 100 {
		return fmt.Sprintf("alta %d", dobro)
	}
	return fmt.Sprintf("normal %d", dobro)
}
