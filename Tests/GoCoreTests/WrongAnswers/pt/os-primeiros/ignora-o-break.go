package main

import "iter"

func Primeiros[T any](seq iter.Seq[T], n int) iter.Seq[T] {
	return func(yield func(T) bool) {
		if n <= 0 {
			return
		}
		entregues := 0
		for v := range seq {
			yield(v)
			entregues++
			if entregues == n {
				return
			}
		}
	}
}
