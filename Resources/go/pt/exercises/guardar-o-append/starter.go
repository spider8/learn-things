// Faça compilar: o resultado do append não é guardado.

package main

// Adicionar devolve a lista com o item no fim.
func Adicionar(lista []string, item string) []string {
	append(lista, item)
	return lista
}
