package main

import "iter"

// First entrega no máximo os n primeiros valores de seq.
func First[T any](seq iter.Seq[T], n int) iter.Seq[T] {
	return func(yield func(T) bool) {
		if n <= 0 {
			return
		}
		var list []T
		for v := range seq {
			list = append(list, v)
			if len(list) == n {
				break
			}
		}
		for _, v := range list {
			if !yield(v) {
				return
			}
		}
	}
}
