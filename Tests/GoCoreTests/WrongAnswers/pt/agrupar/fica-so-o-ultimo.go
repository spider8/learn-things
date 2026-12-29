package main

func Agrupar[T any, K comparable](lista []T, chave func(T) K) map[K][]T {
	grupos := map[K][]T{}
	for _, v := range lista {
		grupos[chave(v)] = []T{v}
	}
	return grupos
}
