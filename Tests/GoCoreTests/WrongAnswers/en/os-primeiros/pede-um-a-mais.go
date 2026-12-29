package main

import "iter"

func First[T any](seq iter.Seq[T], n int) iter.Seq[T] {
	return func(yield func(T) bool) {
		delivered := 0
		for v := range seq {
			if delivered == n || !yield(v) {
				return
			}
			delivered++
		}
	}
}
