package main

import "iter"

// First entrega no máximo os n primeiros valores de seq.
func First[T any](seq iter.Seq[T], n int) iter.Seq[T] {
	return func(yield func(T) bool) {
		if n <= 1 {
			return
		}
		delivered := 0
		for v := range seq {
			delivered++
			if !yield(v) || delivered == n {
				return
			}
		}
	}
}
