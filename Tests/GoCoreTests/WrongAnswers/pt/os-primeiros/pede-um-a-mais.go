package main

import "iter"

func Primeiros[T any](seq iter.Seq[T], n int) iter.Seq[T] {
	return func(yield func(T) bool) {
		entregues := 0
		for v := range seq {
			if entregues == n || !yield(v) {
				return
			}
			entregues++
		}
	}
}
