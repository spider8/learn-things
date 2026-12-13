package main

func Filtrar[T any](lista []T, manter func(T) bool) []T {
	saida := lista[:0]
	for _, v := range lista {
		if manter(v) {
			saida = append(saida, v)
		}
	}
	return saida
}
