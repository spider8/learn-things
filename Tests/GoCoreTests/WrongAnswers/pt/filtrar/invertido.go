package main

// Guarda os que deviam sair.
func Filtrar[T any](lista []T, manter func(T) bool) []T {
	var saida []T
	for _, v := range lista {
		if !manter(v) {
			saida = append(saida, v)
		}
	}
	return saida
}
