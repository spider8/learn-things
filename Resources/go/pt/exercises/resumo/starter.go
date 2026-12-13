// Faça passar pelo go vet: os verbos não batem com os valores.

package main

import "fmt"

// Resumo devolve uma frase como "Ana fez 3 pedidos".
func Resumo(nome string, pedidos int) string {
	return fmt.Sprintf("%d fez %s pedidos", nome, pedidos)
}
