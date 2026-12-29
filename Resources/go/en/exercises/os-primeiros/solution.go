package main

import "iter"

// First hands over at most the first n values of seq.
func First[T any](seq iter.Seq[T], n int) iter.Seq[T] {
	return func(yield func(T) bool) {
		if n <= 0 {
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
