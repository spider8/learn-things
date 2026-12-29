package main

import "iter"

func Primeiros[T any](seq iter.Seq[T], n int) iter.Seq[T] {
	return func(yield func(T) bool) {
		if n <= 0 {
			return
		}
		for v := range seq {
			n--
			if !yield(v) || n == 0 {
				return
			}
		}
	}
}
