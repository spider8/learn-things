package main

import "iter"

// Primeiros entrega no máximo os n primeiros valores de seq.
func Primeiros[T any](seq iter.Seq[T], n int) iter.Seq[T] {
	return func(yield func(T) bool) {
		if n <= 0 {
			return
		}
		var lista []T
		for v := range seq {
			lista = append(lista, v)
			if len(lista) == n {
				break
			}
		}
		for _, v := range lista {
			if !yield(v) {
				return
			}
		}
	}
}
