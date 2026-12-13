package main

// Filtrar devolve os elementos de lista para os quais manter devolve true.
func Filtrar[T any](lista []T, manter func(T) bool) []T {
	var saida []T
	for _, v := range lista {
		if manter(v) {
			saida = append(saida, v)
		}
	}
	return saida
}
