package main

import "iter"

func First[T any](seq iter.Seq[T], n int) iter.Seq[T] {
	return func(yield func(T) bool) {
		if n <= 0 {
			return
		}
		delivered := 0
		for v := range seq {
			yield(v)
			delivered++
			if delivered == n {
				return
			}
		}
	}
}
