package main

import "fmt"

// Summary devolve uma frase como "Ana fez 3 pedidos".
func Summary(name string, orders int) string {
	return fmt.Sprintf("%v fez %v pedidos", orders, name)
}
