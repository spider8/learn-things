package main

import "fmt"

// Resumo devolve uma frase como "Ana fez 3 pedidos".
func Resumo(nome string, pedidos int) string {
	return fmt.Sprintf("%s fez %d pedidos", nome, pedidos)
}
