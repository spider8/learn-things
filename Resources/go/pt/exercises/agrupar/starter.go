package main

// Group separa os itens pela chave de cada um.
func Group[T any, K comparable](list []T, key func(T) K) map[K][]T {
	return nil
}
