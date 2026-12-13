package main

// Adicionar devolve a lista com o item no fim.
func Adicionar(lista []string, item string) []string {
	lista = append(lista, item)
	return lista
}
