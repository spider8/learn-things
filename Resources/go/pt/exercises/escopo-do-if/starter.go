// Faça compilar: a última linha usa uma variável que já deixou de existir.

package main

import "fmt"

// Band devolve "alta" ou "normal", seguido do dobro do valor.
func Band(value int) string {
	if double := value * 2; double > 100 {
		return fmt.Sprintf("alta %d", double)
	}
	return fmt.Sprintf("normal %d", double)
}
