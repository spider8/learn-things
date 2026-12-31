// Faça passar pelo go vet: os verbos não batem com os valores.

package main

import "fmt"

// Summary devolve uma frase como "Ana fez 3 pedidos".
func Summary(name string, orders int) string {
	return fmt.Sprintf("%d fez %s pedidos", name, orders)
}
