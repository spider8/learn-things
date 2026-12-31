// Faça compilar: o resultado do append não é guardado.

package main

// Add devolve a lista com o item no fim.
func Add(list []string, item string) []string {
	append(list, item)
	return list
}
