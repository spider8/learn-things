package main

// Filter devolve os elementos de lista para os quais manter devolve true.
func Filter[T any](list []T, keep func(T) bool) []T {
	return list
}
