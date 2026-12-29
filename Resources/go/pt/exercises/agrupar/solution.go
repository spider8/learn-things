package main

// Agrupar separa os itens pela chave de cada um.
func Agrupar[T any, K comparable](lista []T, chave func(T) K) map[K][]T {
	grupos := map[K][]T{}
	for _, v := range lista {
		k := chave(v)
		grupos[k] = append(grupos[k], v)
	}
	return grupos
}
