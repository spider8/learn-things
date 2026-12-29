package main

import "iter"

// Primeiros entrega no máximo os n primeiros valores de seq.
func Primeiros[T any](seq iter.Seq[T], n int) iter.Seq[T] {
	return func(yield func(T) bool) {
		if n <= 1 {
			return
		}
		entregues := 0
		for v := range seq {
			entregues++
			if !yield(v) || entregues == n {
				return
			}
		}
	}
}
